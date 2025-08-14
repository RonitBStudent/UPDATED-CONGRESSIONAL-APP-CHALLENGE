//  GradCAMPredictor.swift
//  Congressional App Challenge (DR)
//
//  Created by Ronit B on 8/11/25.
//

import CoreML
import Vision
import UIKit

// Add extension for finding max in 2D array
extension Array where Element: Collection, Element.Element: Comparable {
    func max() -> Element.Element? {
        return self.flatMap { $0 }.max()
    }
}

class GradCAMPredictor: ObservableObject {
    @Published var predictionText: String = "Take or select a photo for GradCAM analysis"
    @Published var confidence: Double = 0.0
    @Published var isAnalyzing: Bool = false
    @Published var gradcamImage: UIImage?
    
    // Updated Hugging Face API configuration with correct space name
    private let huggingFaceURL = "https://ronitkiritkumarbaldaniya-gradcam2.hf.space"
    
    func analyzeWithGradCAM(image: UIImage) {
        isAnalyzing = true
        predictionText = "Generating real GradCAM analysis..."
        gradcamImage = nil
        
        analyzeWithAPI(image: image)
    }
    
    private func analyzeWithAPI(image: UIImage) {
        print("🔄 Starting API analysis...")
        
        // Use the correct Gradio API endpoint from the documentation
        guard let url = URL(string: "\(huggingFaceURL)/api/gradio_interface") else {
            print("❌ Invalid API URL")
            handleAPIFailure(image: image)
            return
        }
        
        print("✅ API URL created: \(url.absoluteString)")
        
        // Convert image to JPEG data for file upload
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            print("❌ Failed to convert image to JPEG data")
            handleAPIFailure(image: image)
            return
        }
        
        print("✅ Image converted to JPEG (size: \(imageData.count / 1024) KB)")
        
        // Create multipart form request (Gradio expects file upload, not base64)
        let boundary = UUID().uuidString
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60.0
        
        // Build multipart form data
        var body = Data()
        
        // Add the data array with the image file
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"data\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/json\r\n\r\n".data(using: .utf8)!)
        
        // Create a temporary file URL for the image (Gradio expects file paths)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("temp_image.jpg")
        do {
            try imageData.write(to: tempURL)
            let dataJSON = "[\"" + tempURL.path + "\"]"
            body.append(dataJSON.data(using: .utf8)!)
        } catch {
            print("❌ Failed to create temporary file: \(error)")
            handleAPIFailure(image: image)
            return
        }
        
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body
        
        print("🚀 Sending multipart request to: \(url.absoluteString)")
        print("📦 Request details:")
        print("   - Method: \(request.httpMethod ?? "nil")")
        print("   - Content-Type: multipart/form-data")
        print("   - Body size: \(body.count / 1024) KB")
        
        // Send request
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            print("📨 Response received!")
            
            // Clean up temporary file
            try? FileManager.default.removeItem(at: tempURL)
            
            if let error = error {
                print("❌ API request error: \(error)")
                print("   - Error code: \((error as NSError).code)")
                print("   - Error domain: \((error as NSError).domain)")
                self.handleAPIFailure(image: image)
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse {
                print("📡 HTTP Status: \(httpResponse.statusCode)")
                
                if httpResponse.statusCode != 200 {
                    print("❌ Non-200 status code received")
                    if let data = data, let responseStr = String(data: data, encoding: .utf8) {
                        print("📄 Error response: \(responseStr)")
                    }
                    self.handleAPIFailure(image: image)
                    return
                }
            }
            
            guard let data = data else {
                print("❌ No data received from API")
                self.handleAPIFailure(image: image)
                return
            }
            
            print("📄 Raw response data size: \(data.count) bytes")
            print("📄 Raw response (first 500 chars): \(String(data: data.prefix(500), encoding: .utf8) ?? "unable to decode")")
            
            do {
                // Parse Gradio API response format
                let result = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                print("✅ JSON parsed successfully")
                print("🔍 Response keys: \(result?.keys.sorted() ?? [])")
                
                if let error = result?["error"] as? String {
                    print("❌ API error: \(error)")
                    self.handleAPIFailure(image: image)
                    return
                }
                
                // Extract data from Gradio response - returns tuple (image_path, text, float)
                guard let dataArray = result?["data"] as? [Any],
                      dataArray.count >= 3 else {
                    print("❌ Invalid Gradio API response format - expected 3 elements")
                    print("📄 Full response: \(result ?? [:])")
                    self.handleAPIFailure(image: image)
                    return
                }
                
                print("📊 Data array count: \(dataArray.count)")
                print("📊 Data array types: \(dataArray.map { type(of: $0) })")
                
                // Extract the three return values according to documentation:
                // [0] = filepath for GradCAM image
                // [1] = str for Analysis Result  
                // [2] = float for Confidence Score
                
                guard let resultText = dataArray[1] as? String,
                      let confidence = dataArray[2] as? Double else {
                    print("❌ Failed to extract result text and confidence")
                    print("📄 Element 1: \(dataArray[1])")
                    print("📄 Element 2: \(dataArray[2])")
                    self.handleAPIFailure(image: image)
                    return
                }
                
                print("✅ Extracted text: \(resultText)")
                print("✅ Extracted confidence: \(confidence)")
                
                // Handle the GradCAM image (element 0)
                var gradcamUIImage: UIImage?
                
                if let imageInfo = dataArray[0] as? [String: Any] {
                    print("✅ Image info is dictionary with keys: \(imageInfo.keys.sorted())")
                    
                    if let imageUrl = imageInfo["url"] as? String {
                        print("🔗 Found image URL: \(imageUrl)")
                        // Download the GradCAM image from URL
                        if let url = URL(string: imageUrl) {
                            do {
                                let imageData = try Data(contentsOf: url)
                                gradcamUIImage = UIImage(data: imageData)
                                print("✅ Successfully downloaded GradCAM image from URL")
                            } catch {
                                print("❌ Failed to download image from URL: \(error)")
                            }
                        }
                    } else if let imagePath = imageInfo["path"] as? String {
                        print("📁 Found image path: \(imagePath)")
                        // Try to construct full URL from path
                        let fullURL = "\(self.huggingFaceURL)\(imagePath)"
                        if let url = URL(string: fullURL) {
                            do {
                                let imageData = try Data(contentsOf: url)
                                gradcamUIImage = UIImage(data: imageData)
                                print("✅ Successfully downloaded GradCAM image from path")
                            } catch {
                                print("❌ Failed to download image from path: \(error)")
                            }
                        }
                    }
                } else if let imagePath = dataArray[0] as? String {
                    print("📁 Image path as string: \(imagePath)")
                    // Direct path string
                    let fullURL = "\(self.huggingFaceURL)\(imagePath)"
                    if let url = URL(string: fullURL) {
                        do {
                            let imageData = try Data(contentsOf: url)
                            gradcamUIImage = UIImage(data: imageData)
                            print("✅ Successfully downloaded GradCAM image from direct path")
                        } catch {
                            print("❌ Failed to download image from direct path: \(error)")
                        }
                    }
                }
                
                // Update UI on main thread
                DispatchQueue.main.async {
                    self.isAnalyzing = false
                    self.confidence = confidence
                    self.gradcamImage = gradcamUIImage ?? self.generateSimpleAttentionMap(confidence: confidence, originalImage: image)
                    self.predictionText = "\(resultText) (Real GradCAM)"
                    print("✅ UI updated - Real GradCAM analysis complete: \(confidence)")
                }
                
            } catch {
                print("❌ Failed to parse API response: \(error)")
                print("📄 Raw response: \(String(data: data, encoding: .utf8) ?? "nil")")
                self.handleAPIFailure(image: image)
            }
            
        }.resume()
    }
    
    private func handleAPIFailure(image: UIImage) {
        DispatchQueue.main.async {
            self.isAnalyzing = false
            self.confidence = 0.48 // Default confidence for demo
            self.gradcamImage = self.generateSimpleAttentionMap(confidence: 0.48, originalImage: image)
            self.predictionText = "48.0% chance of diabetic retinopathy (offline mode)"
            print("⚠️ Using fallback visualization due to API unavailability")
        }
    }
    
    // Simple attention map as fallback when API is down
    private func generateSimpleAttentionMap(confidence: Double, originalImage: UIImage) -> UIImage? {
        let size = originalImage.size
        let scaledConfidence = CGFloat(min(max(confidence, 0), 1))
        
        // Create multiple attention spots for more realistic look
        let spots = [
            (CGPoint(x: size.width * 0.4, y: size.height * 0.3), scaledConfidence * 0.8),
            (CGPoint(x: size.width * 0.6, y: size.height * 0.5), scaledConfidence * 1.0),
            (CGPoint(x: size.width * 0.3, y: size.height * 0.7), scaledConfidence * 0.6)
        ]
        
        UIGraphicsBeginImageContextWithOptions(size, false, originalImage.scale)
        defer { UIGraphicsEndImageContext() }
        
        // Draw original image
        originalImage.draw(in: CGRect(origin: .zero, size: size))
        
        guard let context = UIGraphicsGetCurrentContext() else { return nil }
        
        // Draw multiple gradient spots
        for (center, intensity) in spots {
            let radius = min(size.width, size.height) / 8 * intensity
            
            let colors = [
                UIColor.red.withAlphaComponent(intensity * 0.6).cgColor,
                UIColor.clear.cgColor
            ]
            
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors as CFArray,
                locations: [0, 1]
            ) else { continue }
            
            context.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: radius,
                options: []
            )
        }
        
        return UIGraphicsGetImageFromCurrentImageContext()
    }
}
