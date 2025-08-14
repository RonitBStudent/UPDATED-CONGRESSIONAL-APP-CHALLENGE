import gradio as gr
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision.models as models
from torchvision.models.efficientnet import EfficientNet_B4_Weights
import torchvision.transforms as transforms
import numpy as np
import cv2
from PIL import Image
import matplotlib.pyplot as plt
import matplotlib.cm as cm
import io
import base64
import json
import os
import albumentations as A
from albumentations.pytorch import ToTensorV2

# GradCAM implementation (matching your training script)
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

# Your exact GradCAM EfficientNet model implementation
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
        
        # Replace classifier with your ACTUAL trained architecture (matching the error message)
        num_ftrs = self.backbone.classifier[1].in_features
        self.classifier = nn.Sequential(
            nn.Dropout(0.4),
            nn.Linear(num_ftrs, 1024),  # This matches the checkpoint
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
        for m in self.classifier.modules():
            if isinstance(m, nn.Linear):
                nn.init.xavier_uniform_(m.weight, gain=nn.init.calculate_gain('relu'))
                if m.bias is not None:
                    nn.init.constant_(m.bias, 0)
    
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
    """Load model using your EXACT implementation"""
    global model, device
    
    try:
        device = torch.device('cuda' if torch.cuda.is_available() else 'cpu')
        print(f"Using device: {device}")
        
        # Initialize model
        model = GradCAMEfficientNet(num_classes=1, pretrained=False)
        
        # Load the 0.9937 AUC model
        checkpoint = torch.load('best_model_auc_0.9937.pth', map_location=device)
        
        # Handle both full model and state_dict loading
        if 'model_state_dict' in checkpoint:
            model.load_state_dict(checkpoint['model_state_dict'])
        else:
            model.load_state_dict(checkpoint)
        
        model = model.to(device)
        model.eval()
        
        print("✅ Loaded trained model weights with 99.37% AUC!")
        return True
        
    except Exception as e:
        print(f"❌ Error loading model: {e}")
        return False

def generate_gradcam(model, image):
    """Generate GradCAM using your EXACT implementation"""
    # Convert PIL Image to numpy array
    if isinstance(image, Image.Image):
        image_np = np.array(image.convert('RGB'))
    else:
        image_np = image
    
    original_image = image_np.copy()
    image_resized = cv2.resize(image_np, (224, 224))
    
    # Define transforms (must match training) - YOUR EXACT TRANSFORMS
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
    
    # Create visualization - YOUR EXACT METHOD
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
    
    return Image.fromarray(superimposed_img), label, confidence

def analyze_fundus_image(image):
    """Main function using your EXACT GradCAM approach"""
    global model, device
    
    if model is None:
        if not load_model():
            return None, "Error: Could not load model", 0.0
    
    try:
        # Generate GradCAM using your exact implementation
        result_image, label, confidence = generate_gradcam(model, image)
        
        # Format result
        percentage = confidence * 100
        result_text = f"Prediction: {label} with {percentage:.1f}% confidence"
        
        return result_image, result_text, confidence
        
    except Exception as e:
        print(f"Error during analysis: {e}")
        return None, f"Error during analysis: {str(e)}", 0.0

def gradio_interface(image):
    """Gradio interface function"""
    if image is None:
        return None, "Please upload a fundus image", 0.0
    
    gradcam_image, result_text, probability = analyze_fundus_image(image)
    return gradcam_image, result_text, probability

# API endpoint for iOS app - Fixed version
def api_analyze_ios(image_base64):
    """API endpoint that accepts base64 image string and returns JSON with results"""
    try:
        # Decode base64 image
        image_data = base64.b64decode(image_base64)
        image = Image.open(io.BytesIO(image_data))
        
        # Analyze image
        gradcam_image, result_text, probability = analyze_fundus_image(image)
        
        if gradcam_image is None:
            return {
                "error": result_text,
                "probability": 0.0,
                "gradcam_image": None,
                "success": False
            }
        
        # Convert result image to base64
        buffer = io.BytesIO()
        gradcam_image.save(buffer, format='PNG')
        gradcam_base64 = base64.b64encode(buffer.getvalue()).decode()
        
        return {
            "probability": probability,
            "result_text": result_text,
            "gradcam_image": gradcam_base64,
            "success": True
        }
        
    except Exception as e:
        return {
            "error": f"API Error: {str(e)}",
            "probability": 0.0,
            "gradcam_image": None,
            "success": False
        }

# Create Gradio interface
def create_interface():
    # Main web interface
    with gr.Blocks(title="Diabetic Retinopathy GradCAM Analysis") as demo:
        gr.Markdown("# 🔬 Diabetic Retinopathy Detection with GradCAM")
        gr.Markdown("Upload a fundus image to get AI analysis with visual explanation using GradCAM")
        
        with gr.Row():
            with gr.Column():
                input_image = gr.Image(type="pil", label="Upload Fundus Image")
                analyze_btn = gr.Button("🔍 Analyze with GradCAM", variant="primary")
            
            with gr.Column():
                output_image = gr.Image(label="GradCAM Visualization")
                result_text = gr.Textbox(label="Analysis Result", interactive=False)
                confidence = gr.Number(label="Confidence Score", interactive=False)
        
        analyze_btn.click(
            fn=gradio_interface,
            inputs=[input_image],
            outputs=[output_image, result_text, confidence]
        )
        
        # Examples section
        gr.Markdown("## 📚 How to Use")
        gr.Markdown("""
        1. Upload a fundus (retinal) image
        2. Click 'Analyze with GradCAM' 
        3. View the heatmap overlay showing which areas the AI focused on
        4. Red/warm colors indicate areas of high importance for the diagnosis
        """)
    
    return demo

# Create API interface for iOS app
def create_api_interface():
    api = gr.Interface(
        fn=api_analyze_ios,
        inputs=gr.Textbox(label="Base64 Image Data"),
        outputs=gr.JSON(label="Analysis Result"),
        title="iOS API Endpoint",
        description="API endpoint for iOS app - send base64 encoded image"
    )
    return api

# Initialize model on startup
print("Initializing model...")
load_model()

# Create and launch interface
if __name__ == "__main__":
    demo = create_interface()
    api = create_api_interface()
    
    # Launch main interface
    demo.launch(server_name="0.0.0.0", server_port=7860, share=True)
    
    # Launch API interface on different endpoint
    api.launch(server_name="0.0.0.0", server_port=7861, share=True)
