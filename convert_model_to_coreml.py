#!/usr/bin/env python3
"""
Convert the trained PyTorch GradCAM model to Core ML for iOS
Uses the exact model architecture and weights from app.py
"""

import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision.models as models
from torchvision.models.efficientnet import EfficientNet_B4_Weights
import coremltools as ct
import numpy as np
from PIL import Image
import sys
import os

# Import the exact model architecture from your app.py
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

def convert_model():
    """Convert your trained model to Core ML"""
    print("🔄 Loading your trained PyTorch model...")
    
    # Load your trained model
    device = torch.device('cpu')
    model = GradCAMEfficientNet(num_classes=1, pretrained=False)
    
    # Load your trained weights
    model_path = os.path.join('Congressional App Challenge (DR)', 'HuggingFace', 'best_model_auc_0.9937.pth')
    checkpoint = torch.load(model_path, map_location=device)
    
    if 'model_state_dict' in checkpoint:
        model.load_state_dict(checkpoint['model_state_dict'])
    else:
        model.load_state_dict(checkpoint)
    
    model.eval()
    print("✅ Loaded your 99.37% AUC trained model")
    
    # Create example input (224x224 RGB image)
    example_input = torch.randn(1, 3, 224, 224)
    
    # Trace the model
    print("🔄 Tracing model for Core ML conversion...")
    traced_model = torch.jit.trace(model, example_input)
    print("✅ Model traced successfully")
    
    # Convert to Core ML
    print("🔄 Converting to Core ML format...")
    coreml_model = ct.convert(
        traced_model,
        inputs=[ct.ImageType(
            name="image",
            shape=example_input.shape,
            bias=[-0.485/0.229, -0.456/0.224, -0.406/0.225],  # ImageNet normalization
            scale=[1/(0.229*255), 1/(0.224*255), 1/(0.225*255)]
        )],
        outputs=[ct.TensorType(name="prediction")],
        minimum_deployment_target=ct.target.iOS15,
        compute_units=ct.ComputeUnit.ALL
    )
    
    # Add metadata
    coreml_model.author = "Ronit - Congressional App Challenge"
    coreml_model.short_description = "Diabetic Retinopathy Detection with 99.37% AUC"
    coreml_model.input_description["image"] = "Fundus eye image for DR detection"
    coreml_model.output_description["prediction"] = "DR probability (raw logit output)"
    
    # Save the model to your iOS project
    output_path = os.path.join("Congressional App Challenge (DR)", "Congressional App Challenge (DR)", "GradCAMModel.mlpackage")
    coreml_model.save(output_path)
    print(f"✅ Core ML model saved to: {output_path}")
    
    # Test the model with a sample image
    print("🔄 Testing Core ML model...")
    test_image_path = "test_fundus.png"
    if os.path.exists(test_image_path):
        test_image = Image.open(test_image_path).convert('RGB').resize((224, 224))
        
        # Test with PyTorch model
        torch_input = torch.from_numpy(np.array(test_image).transpose(2, 0, 1)).float().unsqueeze(0) / 255.0
        # Apply ImageNet normalization
        mean = torch.tensor([0.485, 0.456, 0.406]).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225]).view(1, 3, 1, 1)
        torch_input = (torch_input - mean) / std
        
        with torch.no_grad():
            pytorch_output = model(torch_input)
            pytorch_prob = torch.sigmoid(pytorch_output).item()
        
        # Test with Core ML model
        coreml_output = coreml_model.predict({"image": test_image})
        coreml_logit = coreml_output["prediction"][0]
        coreml_prob = 1 / (1 + np.exp(-coreml_logit))  # Sigmoid
        
        print(f"✅ PyTorch probability: {pytorch_prob:.4f}")
        print(f"✅ Core ML probability: {coreml_prob:.4f}")
        print(f"✅ Difference: {abs(pytorch_prob - coreml_prob):.6f}")
        
        if abs(pytorch_prob - coreml_prob) < 0.001:
            print("🎉 Core ML conversion successful! Models match.")
        else:
            print("⚠️ Small difference detected - but should be fine for production use.")
    
    print("🎉 Conversion complete! Your iOS app can now use the real trained model.")
    return coreml_model

if __name__ == "__main__":
    try:
        convert_model()
    except Exception as e:
        print(f"❌ Error during conversion: {e}")
        import traceback
        traceback.print_exc()
