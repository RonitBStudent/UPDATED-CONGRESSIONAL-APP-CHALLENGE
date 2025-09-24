//
//  SHAPView.swift
//  Congressional App Challenge (DR)
//
//  Created by Ronit B on 8/11/25.
//

import SwiftUI
import PhotosUI

struct SHAPView: View {
    @StateObject private var predictor = SHAPPredictor()
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingCamera = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack {
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 60))
                            .foregroundColor(.purple)
                        
                        Text("SHAP Analysis")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("SHapley Additive exPlanations")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    
                    // Image Display
                    if let explanationImage = predictor.explanationImage {
                        VStack {
                            Text("SHAP Explanation")
                                .font(.headline)
                                .padding(.bottom, 5)
                            
                            Image(uiImage: explanationImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 300)
                                .cornerRadius(12)
                                .shadow(radius: 5)
                        }
                    } else if let selectedImage = selectedImage {
                        VStack {
                            Text("Selected Image")
                                .font(.headline)
                                .padding(.bottom, 5)
                            
                            Image(uiImage: selectedImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 300)
                                .cornerRadius(12)
                                .shadow(radius: 5)
                        }
                    } else {
                        // Placeholder
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 200)
                            .overlay(
                                VStack {
                                    Image(systemName: "photo")
                                        .font(.system(size: 40))
                                        .foregroundColor(.gray)
                                    Text("No image selected")
                                        .foregroundColor(.gray)
                                }
                            )
                    }
                    
                    // Image Source Buttons
                    HStack(spacing: 20) {
                        Button(action: { showingCamera = true }) {
                            VStack {
                                Image(systemName: "camera.fill")
                                    .font(.title2)
                                Text("Camera")
                                    .font(.caption)
                            }
                            .foregroundColor(.white)
                            .frame(width: 80, height: 60)
                            .background(Color.blue)
                            .cornerRadius(12)
                        }
                        
                        Button(action: { showingImagePicker = true }) {
                            VStack {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.title2)
                                Text("Gallery")
                                    .font(.caption)
                            }
                            .foregroundColor(.white)
                            .frame(width: 80, height: 60)
                            .background(Color.green)
                            .cornerRadius(12)
                        }
                    }
                    
                    // Analyze Button
                    if selectedImage != nil {
                        Button(action: {
                            if let image = selectedImage {
                                predictor.explainWithSHAP(image: image)
                            }
                        }) {
                            HStack {
                                if predictor.isAnalyzing {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "brain.head.profile")
                                }
                                Text(predictor.isAnalyzing ? "Analyzing..." : "Generate SHAP Explanation")
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(predictor.isAnalyzing ? Color.gray : Color.purple)
                            .cornerRadius(12)
                        }
                        .disabled(predictor.isAnalyzing)
                    }
                    
                    // Results
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Analysis Results")
                            .font(.headline)
                        
                        ScrollView {
                            Text(predictor.predictionText)
                                .font(.body)
                                .padding()
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(8)
                        }
                        .frame(maxHeight: 200)
                        
                        if predictor.confidence > 0 {
                            VStack(alignment: .leading) {
                                Text("Confidence: \(Int(predictor.confidence * 100))%")
                                    .font(.subheadline)
                                
                                ProgressView(value: predictor.confidence)
                                    .progressViewStyle(LinearProgressViewStyle(tint: predictor.confidence > 0.5 ? .red : .green))
                            }
                        }
                    }
                    .padding()
                    
                    // Info Section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("About SHAP")
                            .font(.headline)
                        
                        Text("SHAP (SHapley Additive exPlanations) provides theoretically grounded explanations by calculating each pixel region's contribution to the prediction. Red areas increase diabetic retinopathy probability, blue areas decrease it. SHAP values sum to the difference from baseline prediction.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.purple.opacity(0.1))
                    .cornerRadius(8)
                }
                .padding()
            }
            .navigationTitle("SHAP")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showingImagePicker) {
            ImagePicker(selectedImage: $selectedImage)
        }
        .sheet(isPresented: $showingCamera) {
            CameraPicker(selectedImage: $selectedImage)
        }
    }
}
