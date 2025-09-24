//
//  RetinopathyPredictor.swift
//  Congressional App Challenge (DR)
//
//  Created by Ronit B on 7/25/25.
//

import CoreML
import Vision
import UIKit

class RetinopathyPredictor: ObservableObject {
    @Published var predictionText: String = "Take or select a photo to analyze"
    @Published var confidence: Double = 0.0
    @Published var isAnalyzing: Bool = false
    
    private let model: VNCoreMLModel?
    
    init() {
        // Initialize predictor
        // The model class name is auto-generated as "RetinopathyProbability"
        if let model = try? RetinopathyProbability(configuration: MLModelConfiguration()).model,
           let visionModel = try? VNCoreMLModel(for: model) {
            self.model = visionModel
            print("✅ RetinopathyProbability model loaded successfully")
        } else {
            self.model = nil
            print("❌ Error: Could not load RetinopathyProbability model")
        }
    }
    
    func predict(image: UIImage) {
        guard let ciImage = CIImage(image: image) else {
            predictionText = "Error: Could not process image"
            return
        }
        
        isAnalyzing = true
        predictionText = "Analyzing..."
        
        let request = VNCoreMLRequest(model: model!) { [weak self] request, error in
            guard let self = self else { return }
            
            DispatchQueue.main.async {
                self.isAnalyzing = false
                
                if let error = error {
                    self.predictionText = "Error: \(error.localizedDescription)"
                    return
                }
                
                guard let results = request.results as? [VNCoreMLFeatureValueObservation],
                      let firstResult = results.first,
                      let multiArray = firstResult.featureValue.multiArrayValue,
                      multiArray.count > 0 else {
                    self.predictionText = "Error: Could not get results"
                    return
                }
                
                // Get the probability (first and only value in the array)
                let probability = Double(truncating: multiArray[0])
                self.confidence = probability
                
                // Format the result
                let percentage = probability * 100
                self.predictionText = String(format: "%.1f%% chance of diabetic retinopathy", percentage)
            }
        }
        
        // Run the request
        let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up)
        DispatchQueue.global(qos: .userInitiated).async {
            try? handler.perform([request])
        }
    }
}
