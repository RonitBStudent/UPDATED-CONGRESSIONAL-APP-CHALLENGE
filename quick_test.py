#!/usr/bin/env python3
from gradio_client import Client, handle_file

print("🧪 Quick test of your Gradio space with CORRECT format...")
print("=" * 50)

try:
    # Connect to your Gradio space
    client = Client("ronitkiritkumarbaldaniya/GradCam2")
    print("✅ Successfully connected to your Gradio space!")
    
    # Create a simple test image
    from PIL import Image
    import numpy as np
    
    # Create a realistic-looking fundus image (brown background with some patterns)
    test_image = Image.new('RGB', (224, 224), color=(139, 69, 19))
    img_array = np.array(test_image)
    
    # Add some circular patterns to make it look more like a fundus image
    center = (112, 112)
    y, x = np.ogrid[:224, :224]
    mask = (x - center[0])**2 + (y - center[1])**2 < 30**2
    img_array[mask] = [255, 200, 150]  # Lighter center (optic disc)
    
    # Add some vessel-like patterns
    for i in range(0, 224, 20):
        img_array[i:i+2, :] = [180, 100, 60]  # Horizontal lines
        img_array[:, i:i+2] = [180, 100, 60]  # Vertical lines
    
    test_image = Image.fromarray(img_array.astype('uint8'))
    test_image.save("test_fundus_quick.png")
    
    print("📸 Test image created")
    
    # Test the API with handle_file() - this is the correct way!
    print("🔬 Testing with handle_file() format...")
    result = client.predict(
        image=handle_file("test_fundus_quick.png"),  # Use handle_file!
        api_name="/predict"
    )
    
    print("🎉 SUCCESS! Your Gradio space is working!")
    print(f"📊 Result type: {type(result)}")
    print(f"📊 Result length: {len(result) if hasattr(result, '__len__') else 'N/A'}")
    
    if isinstance(result, (list, tuple)) and len(result) >= 3:
        print(f"✅ [0] GradCAM Image: {type(result[0])}")
        print(f"✅ [1] Analysis Text: {result[1]}")
        print(f"✅ [2] Confidence: {result[2]}")
        
        # Check if the image result has the expected structure
        if isinstance(result[0], dict):
            print(f"✅ Image dict keys: {list(result[0].keys())}")
            if 'url' in result[0]:
                url = result[0]['url']
                print(f"🔗 Image URL type: {type(url)}")
                print(f"🔗 Image URL preview: {str(url)[:100]}...")
    else:
        print(f"📄 Full result: {result}")
        
except Exception as e:
    print(f"❌ Error: {e}")
    import traceback
    print(f"❌ Full traceback: {traceback.format_exc()}")

print("\n" + "=" * 50)
print("💡 This shows us the EXACT format your Swift app needs to match!")
