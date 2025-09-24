#!/usr/bin/env python3
"""
Simple GradCAM processor for iOS app
Takes an image, runs your trained model, returns GradCAM visualization
"""

import sys
import os
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision.models as models
import numpy as np
import cv2
from PIL import Image
import json
import albumentations as A
from albumentations.pytorch import ToTensorV2

# Add the HuggingFace folder to path so we can import from app.py
sys.path.append(os.path.join(os.path.dirname(__file__), 'Congressional App Challenge (DR)', 'HuggingFace'))

# Your exact GradCAM implementation from app.py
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
        if cam.max() > 0:
            cam = cam / cam.max()
        
        return cam.squeeze().cpu().numpy(), model_output

# Your exact model architecture from app.py
class GradCAMEfficientNet(nn.Module):
    def __init__(self, num_classes=1, pretrained=True):
        super(GradCAMEfficientNet, self).__init__()
        
        # Load EfficientNet-B4 backbone
        if pretrained:
            self.backbone = models.efficientnet_b4(weights=models.EfficientNet_B4_Weights.IMAGENET1K_V1)
        else:
            self.backbone = models.efficientnet_b4(weights=None)
        
        # Get the features and avgpool from backbone
        self.features = self.backbone.features
        self.avgpool = self.backbone.avgpool
        
        # Replace classifier with your ACTUAL trained architecture
        num_ftrs = self.backbone.classifier[1].in_features
        self.classifier = nn.Sequential(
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
    
    def forward(self, x):
        # Forward through features
        x = self.features(x)
        
        # Global average pooling
        x = self.avgpool(x)
        x = torch.flatten(x, 1)
        
        # Classifier
        x = self.classifier(x)
        
        return x

# Global model instance
model = None
device = None

def load_model():
    """Load your trained model"""
    global model, device
    
    try:
        device = torch.device('cuda' if torch.cuda.is_available() else 'cpu')
        print(f"Using device: {device}", file=sys.stderr)
        
        # Initialize model
        model = GradCAMEfficientNet(num_classes=1, pretrained=False)
        
        # Load the trained weights
        model_path = os.path.join(os.path.dirname(__file__), 'Congressional App Challenge (DR)', 'HuggingFace', 'best_model_auc_0.9937.pth')
        checkpoint = torch.load(model_path, map_location=device)
        
        # Handle both full model and state_dict loading
        if 'model_state_dict' in checkpoint:
            model.load_state_dict(checkpoint['model_state_dict'])
        else:
            model.load_state_dict(checkpoint)
        
        model = model.to(device)
        model.eval()
        
        print("✅ Loaded trained model weights with 99.37% AUC!", file=sys.stderr)
        return True
        
    except Exception as e:
        print(f"❌ Error loading model: {e}", file=sys.stderr)
        return False

def generate_gradcam(image_path, output_path):
    """Generate GradCAM for the given image and save result"""
    global model, device
    
    if model is None:
        if not load_model():
            return None
    
    try:
        # Load and preprocess image
        image = Image.open(image_path).convert('RGB')
        image_np = np.array(image)
        original_image = image_np.copy()
        image_resized = cv2.resize(image_np, (224, 224))
        
        # Define transforms (must match training)
        transform = A.Compose([
            A.Normalize(mean=[0.485, 0.456, 0.406],
                       std=[0.229, 0.224, 0.225]),
            ToTensorV2()
        ])
        
        # Prepare input tensor
        input_tensor = transform(image=image_resized)['image'].unsqueeze(0)
        input_tensor = input_tensor.to(device)
        input_tensor.requires_grad = True
        
        # Initialize Grad-CAM with the last conv layer
        target_layer = model.features[-1]
        grad_cam = GradCAM(model=model, target_layer=target_layer)
        
        # Generate heatmap
        model.eval()
        with torch.set_grad_enabled(True):
            heatmap, output = grad_cam(input_tensor)
            pred_class = output.argmax().item()
            confidence = torch.sigmoid(output[0][0]).item()
        
        # Create visualization
        heatmap = cv2.applyColorMap(np.uint8(255 * heatmap), cv2.COLORMAP_JET)
        heatmap = cv2.cvtColor(heatmap, cv2.COLOR_BGR2RGB)
        heatmap = cv2.resize(heatmap, (original_image.shape[1], original_image.shape[0]))
        
        # Superimpose heatmap on original image
        superimposed_img = heatmap * 0.4 + original_image * 0.6
        superimposed_img = np.clip(superimposed_img, 0, 255).astype('uint8')
        
        # Add prediction text
        label = "DR" if pred_class == 1 else "Normal"
        cv2.putText(superimposed_img, f"Pred: {label} ({confidence:.2f})",
                   (10, 30), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (0, 255, 0), 2)
        
        # Save result
        result_image = Image.fromarray(superimposed_img)
        result_image.save(output_path)
        
        # Return results as JSON
        result = {
            "success": True,
            "prediction": label,
            "confidence": confidence,
            "text": f"Prediction: {label} with {confidence*100:.1f}% confidence",
            "output_path": output_path
        }
        
        return result
        
    except Exception as e:
        print(f"Error during analysis: {e}", file=sys.stderr)
        return {
            "success": False,
            "error": str(e)
        }

def main():
    """Main function - called from Swift app"""
    if len(sys.argv) != 3:
        print("Usage: python gradcam_processor.py <input_image_path> <output_image_path>")
        sys.exit(1)
    
    input_path = sys.argv[1]
    output_path = sys.argv[2]
    
    # Generate GradCAM
    result = generate_gradcam(input_path, output_path)
    
    if result:
        # Print result as JSON for Swift to parse
        print(json.dumps(result))
    else:
        print(json.dumps({"success": False, "error": "Failed to process image"}))

if __name__ == "__main__":
    main()
