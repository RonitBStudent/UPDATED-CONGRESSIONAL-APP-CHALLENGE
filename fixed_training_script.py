import os
import random
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
import torch.optim as optim
import torchvision.models as models
import pandas as pd
import yaml
import time
from torch.utils.data import DataLoader, Dataset, WeightedRandomSampler
from sklearn.metrics import roc_auc_score, accuracy_score, precision_score, recall_score, f1_score
import wandb
from tqdm import tqdm
import albumentations as A
from albumentations.pytorch import ToTensorV2
import cv2
import warnings
import coremltools as ct
warnings.filterwarnings('ignore')

# GradCAM implementation for training visualization
class GradCAM:
    def __init__(self, model, target_layer):
        self.model = model
        self.target_layer = target_layer
        self.gradients = None
        self.activations = None
        
        # Register hooks
        self.target_layer.register_forward_hook(self.save_activation)
        self.target_layer.register_backward_hook(self.save_gradient)
    
    def save_activation(self, module, input, output):
        self.activations = output
    
    def save_gradient(self, module, grad_input, grad_output):
        self.gradients = grad_output[0]
    
    def __call__(self, input_tensor, class_idx=None):
        # Forward pass
        model_output = self.model(input_tensor)
        
        if class_idx is None:
            class_idx = torch.argmax(model_output, dim=1)
        
        # Backward pass
        self.model.zero_grad()
        class_score = model_output[:, class_idx].squeeze()
        class_score.backward(retain_graph=True)
        
        # Generate CAM
        gradients = self.gradients.data
        activations = self.activations.data
        
        # Global average pooling of gradients
        weights = torch.mean(gradients, dim=[2, 3], keepdim=True)
        
        # Weighted combination of activation maps
        cam = torch.sum(weights * activations, dim=1, keepdim=True)
        cam = F.relu(cam)  # ReLU to keep positive values
        
        # Normalize
        cam = cam - cam.min()
        cam = cam / cam.max()
        
        return cam.squeeze().cpu().numpy(), model_output

# Custom model class for GradCAM support
class FundusModel(nn.Module):
    def __init__(self, num_classes=1):
        super(FundusModel, self).__init__()
        # Load EfficientNet-B4 backbone
        self.model = models.efficientnet_b4(weights=models.EfficientNet_B4_Weights.IMAGENET1K_V1)
        
        # Replace classifier
        num_ftrs = self.model.classifier[1].in_features
        self.model.classifier = nn.Sequential(
            nn.Dropout(0.4),
            nn.Linear(num_ftrs, 1024),
            nn.BatchNorm1d(1024),
            nn.SiLU(inplace=True),
            nn.Dropout(0.3),
            nn.Linear(1024, 512),
            nn.BatchNorm1d(512),
            nn.SiLU(inplace=True),
            nn.Dropout(0.2),
            nn.Linear(512, num_classes, bias=False)
        )
        
        # Initialize classifier weights
        for m in self.model.classifier.modules():
            if isinstance(m, nn.Linear):
                nn.init.xavier_uniform_(m.weight, gain=nn.init.calculate_gain('relu'))
                if m.bias is not None:
                    nn.init.constant_(m.bias, 0)
    
    def forward(self, x):
        return self.model(x)

# Custom dataset for diabetic retinopathy
class FundusDataset(Dataset):
    def __init__(self, df, img_dir, transforms=None):
        self.df = df.reset_index(drop=True)
        self.img_dir = img_dir
        self.transforms = transforms
        self.image_files = df['image_id'].values
        self.labels = df['diabetic_retinopathy'].astype(np.float32).values

    def __len__(self):
        return len(self.df)

    def __getitem__(self, idx):
        img_path = os.path.join(self.img_dir, self.image_files[idx])
        image = cv2.imread(img_path)
        if image is None:
            print(f"Warning: Could not load image {img_path}")
            image = np.zeros((224, 224, 3), dtype=np.uint8)
        else:
            image = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
        
        label = self.labels[idx]
        
        if self.transforms:
            try:
                augmented = self.transforms(image=image)
                image = augmented['image']
            except Exception as e:
                print(f"Error transforming image {img_path}: {e}")
                image = torch.zeros((3, 224, 224), dtype=torch.float32)
        
        return image, torch.tensor([label], dtype=torch.float32)

def get_transforms(split, config):
    if split == 'train':
        return A.Compose([
            A.Resize(config['img_size'], config['img_size']),
            A.HorizontalFlip(p=0.5),
            A.VerticalFlip(p=0.5),
            A.ShiftScaleRotate(shift_limit=0.1, scale_limit=0.15, rotate_limit=30, p=0.5),
            A.RandomBrightnessContrast(brightness_limit=0.2, contrast_limit=0.2, p=0.5),
            A.Normalize(mean=[0.485, 0.456, 0.406], std=[0.229, 0.224, 0.225]),
            ToTensorV2(),
        ])
    else:
        return A.Compose([
            A.Resize(config['img_size'], config['img_size']),
            A.Normalize(mean=[0.485, 0.456, 0.406], std=[0.229, 0.224, 0.225]),
            ToTensorV2(),
        ])

def compute_metrics(targets, outputs, threshold=0.5):
    """Compute binary classification metrics"""
    preds = (outputs > threshold).astype(int)
    targets = targets.astype(int)
    
    metrics = {}
    try:
        metrics['auc'] = roc_auc_score(targets, outputs)
        metrics['accuracy'] = accuracy_score(targets, preds)
        metrics['precision'] = precision_score(targets, preds, zero_division=0)
        metrics['recall'] = recall_score(targets, preds, zero_division=0)
        metrics['f1'] = f1_score(targets, preds, zero_division=0)
    except Exception as e:
        print(f"Error calculating metrics: {str(e)}")
        metrics = {k: float('nan') for k in ['auc', 'accuracy', 'precision', 'recall', 'f1']}
    
    return metrics

def set_seed(seed=42):
    """Set seed for reproducibility"""
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    torch.cuda.manual_seed_all(seed)
    torch.backends.cudnn.deterministic = True
    torch.backends.cudnn.benchmark = False

def validate(model, val_loader, criterion, device, scaler=None):
    """Run validation on the validation set"""
    model.eval()
    val_loss = 0.0
    all_outputs = []
    all_targets = []
    
    with torch.no_grad():
        for images, targets in val_loader:
            images, targets = images.to(device, non_blocking=True), targets.to(device, non_blocking=True)
            
            with torch.cuda.amp.autocast(enabled=scaler is not None):
                outputs = model(images)
                if targets.dim() == 1:
                    targets = targets.unsqueeze(1)
                loss = criterion(outputs, targets.float())
            
            val_loss += loss.item() * images.size(0)
            probs = torch.sigmoid(outputs).squeeze()
            all_outputs.append(probs.cpu().numpy())
            all_targets.append(targets.cpu().numpy().ravel())
    
    val_loss = val_loss / len(val_loader.dataset)
    
    # Convert to numpy arrays
    all_outputs = np.concatenate(all_outputs).ravel()
    all_targets = np.concatenate(all_targets).ravel()
    
    # Calculate metrics
    metrics = {}
    try:
        if len(np.unique(all_targets)) < 2:
            raise ValueError("Only one class present in validation set")
            
        metrics['auc'] = roc_auc_score(all_targets, all_outputs)
        predictions = (all_outputs > 0.5).astype(int)
        metrics['accuracy'] = accuracy_score(all_targets, predictions)
        metrics['precision'] = precision_score(all_targets, predictions, zero_division=0)
        metrics['recall'] = recall_score(all_targets, predictions, zero_division=0)
        metrics['f1'] = f1_score(all_targets, predictions, zero_division=0)
        metrics['val_loss'] = val_loss
        
        print(f"\n=== Validation Results ===")
        print(f"Loss: {metrics['val_loss']:.4f}")
        print(f"AUC: {metrics['auc']:.4f} | Accuracy: {metrics['accuracy']:.4f}")
        print(f"Precision: {metrics['precision']:.4f} | Recall: {metrics['recall']:.4f} | F1: {metrics['f1']:.4f}")
        
    except Exception as e:
        print(f"\nError calculating metrics: {str(e)}")
        metrics = {
            'auc': 0.5,
            'accuracy': 0.5,
            'precision': 0.0,
            'recall': 0.0,
            'f1': 0.0,
            'val_loss': val_loss
        }
    
    return metrics

def save_checkpoint(model, optimizer, epoch, save_dir, filename='best_model.pth'):
    """Save model checkpoint"""
    os.makedirs(save_dir, exist_ok=True)
    save_path = os.path.join(save_dir, filename)
    torch.save({
        'epoch': epoch,
        'model_state_dict': model.state_dict(),
        'optimizer_state_dict': optimizer.state_dict(),
    }, save_path)
    print(f"Model saved to {save_path}")

def export_model_for_ios(model, save_dir, device):
    """Export model for iOS with GradCAM support"""
    print("\nExporting model for iOS with GradCAM support...")
    
    class ModelWithActivations(torch.nn.Module):
        def __init__(self, model):
            super().__init__()
            self.model = model
            self.activations = None
            
            # Register hook on the last conv layer
            def hook(module, input, output):
                self.activations = output
                
            # Find the last conv layer in EfficientNet
            self.model.model.features[-2].register_forward_hook(hook)
            
        def forward(self, x):
            logits = self.model(x)
            features = self.activations
            return logits, features
    
    # Create wrapped model
    wrapped_model = ModelWithActivations(model).eval().to(device)
    
    # Create dummy input
    dummy_input = torch.randn(1, 3, 224, 224).to(device)
    
    # Trace the model
    with torch.no_grad():
        traced_model = torch.jit.trace(wrapped_model, dummy_input)
    
    # Save PyTorch model
    model_path = os.path.join(save_dir, 'retinopathy_gradcam_model.pt')
    torch.jit.save(traced_model, model_path)
    print(f"PyTorch model saved to {model_path}")
    
    return model_path

def main(config_path):
    # Load config
    with open(config_path) as f:
        config = yaml.safe_load(f)
    
    # Set random seeds for reproducibility
    set_seed(config.get('seed', 42))
    
    # Initialize wandb
    wandb.init(project=config.get('wandb_project', 'diabetic_retinopathy'), 
               name=config.get('run_name', 'experiment'),
               config=config)
    
    print("\nLoading and preparing data...")
    
    # Load data
    train_df = pd.read_csv(config['train_csv'])
    val_df = pd.read_csv(config['val_csv'])
    
    # Print class distribution
    print("\nTraining set class distribution:")
    print(train_df['diabetic_retinopathy'].value_counts().to_dict())
    print("\nValidation set class distribution:")
    print(val_df['diabetic_retinopathy'].value_counts().to_dict())
    
    # Create datasets
    train_ds = FundusDataset(train_df, config['img_dir'], transforms=get_transforms('train', config))
    val_ds = FundusDataset(val_df, config['img_dir'], transforms=get_transforms('val', config))
    
    # Calculate class weights
    class_counts = train_df['diabetic_retinopathy'].value_counts().to_dict()
    total = sum(class_counts.values())
    class_weights = {cls: total/(len(class_counts) * count) for cls, count in class_counts.items()}
    sample_weights = [class_weights[cls] for cls in train_df['diabetic_retinopathy']]
    
    # Create dataloaders
    train_loader = DataLoader(
        train_ds,
        batch_size=config.get('batch_size', 32),
        sampler=WeightedRandomSampler(
            weights=sample_weights,
            num_samples=len(sample_weights),
            replacement=True
        ),
        num_workers=4,
        pin_memory=True,
        drop_last=True,
        persistent_workers=True
    )
    
    val_loader = DataLoader(
        val_ds,
        batch_size=config.get('batch_size', 32) * 2,
        shuffle=False,
        num_workers=4,
        pin_memory=True,
        persistent_workers=True
    )

    # Device setup
    device = torch.device("cuda" if torch.cuda.is_available() else ("mps" if torch.backends.mps.is_available() else "cpu"))
    print(f"\nUsing device: {device}")
    
    # Create model
    model = FundusModel(num_classes=1)
    model = model.to(device)
    
    # Unfreeze all layers
    for param in model.parameters():
        param.requires_grad = True
    
    # Calculate positive weight for loss function
    pos_weight = torch.tensor(
        [(len(train_df) - train_df['diabetic_retinopathy'].sum()) / train_df['diabetic_retinopathy'].sum()],
        dtype=torch.float32,
        device=device
    )
    print(f"\nUsing positive weight for loss: {pos_weight.item():.2f}")
    
    # Loss function
    criterion = nn.BCEWithLogitsLoss(pos_weight=pos_weight)
    
    # Optimizer
    optimizer = optim.AdamW(model.parameters(), lr=1e-4, weight_decay=1e-4)
    
    # Scheduler
    scheduler = optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=config.get('epochs', 30))

    # Training configuration
    best_auc = 0.0
    patience = 10
    patience_counter = 0
    total_epochs = config.get('epochs', 30)
    save_dir = config.get('save_dir', 'checkpoints')
    
    # Initialize gradient scaler
    scaler = torch.cuda.amp.GradScaler() if torch.cuda.is_available() else None
    
    print(f"\nStarting training for {total_epochs} epochs...")
    
    def train_one_epoch(model, train_loader, criterion, optimizer, device, epoch, scaler=None):
        model.train()
        running_loss = 0.0
        all_outputs = []
        all_targets = []
        
        for batch_idx, (images, targets) in enumerate(tqdm(train_loader, desc=f"Epoch {epoch + 1} [Train]", leave=False)):
            images, targets = images.to(device, non_blocking=True), targets.to(device, non_blocking=True)
            
            optimizer.zero_grad()
            
            with torch.cuda.amp.autocast(enabled=scaler is not None):
                outputs = model(images)
                if targets.dim() == 1:
                    targets = targets.unsqueeze(1)
                loss = criterion(outputs, targets.float())
            
            if scaler is not None:
                scaler.scale(loss).backward()
                scaler.step(optimizer)
                scaler.update()
            else:
                loss.backward()
                optimizer.step()
            
            running_loss += loss.item()
            all_outputs.append(outputs.sigmoid().detach().cpu().numpy())
            all_targets.append(targets.cpu().numpy())
        
        # Calculate metrics
        all_outputs = np.concatenate(all_outputs).ravel()
        all_targets = np.concatenate(all_targets).ravel()
        metrics = compute_metrics(all_targets, all_outputs)
        metrics['train_loss'] = running_loss / len(train_loader)
        
        return metrics

    # Training loop
    for epoch in range(total_epochs):
        print(f"\nEpoch {epoch + 1}/{total_epochs}")
        print("-" * 50)
        
        # Train
        train_metrics = train_one_epoch(model, train_loader, criterion, optimizer, device, epoch, scaler)
        
        # Validate
        val_metrics = validate(model, val_loader, criterion, device, scaler)
        
        # Step scheduler
        scheduler.step()
        
        # Log metrics
        metrics = {
            'train/loss': train_metrics['train_loss'],
            'train/auc': train_metrics.get('auc', 0.5),
            'train/accuracy': train_metrics.get('accuracy', 0.5),
            'val/loss': val_metrics['val_loss'],
            'val/auc': val_metrics['auc'],
            'val/accuracy': val_metrics['accuracy'],
            'lr': optimizer.param_groups[0]['lr']
        }
        
        wandb.log(metrics, step=epoch)
        
        # Save best model
        if val_metrics['auc'] > best_auc:
            print(f"Validation AUC improved from {best_auc:.4f} to {val_metrics['auc']:.4f}")
            best_auc = val_metrics['auc']
            save_checkpoint(model, optimizer, epoch, save_dir, f'best_model_auc_{best_auc:.4f}.pth')
            patience_counter = 0
        else:
            patience_counter += 1
            print(f"No improvement for {patience_counter}/{patience} epochs")
        
        # Early stopping
        if patience_counter >= patience:
            print(f"\nEarly stopping at epoch {epoch + 1}")
            break
    
    print("\nTraining completed!")
    print(f"Best validation AUC: {best_auc:.4f}")
    
    # Export model for iOS
    export_model_for_ios(model, save_dir, device)
    
    # Log best metrics
    if wandb.run is not None:
        wandb.run.summary["best_val_auc"] = best_auc
        wandb.finish()

if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument('--config', type=str, required=True)
    args = parser.parse_args()
    
    main(args.config)