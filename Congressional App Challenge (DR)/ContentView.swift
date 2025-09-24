//
//  ContentView.swift
//  Congressional App Challenge (DR)
//
//  Created by Ronit B on 8/10/25.
//

import SwiftUI
import PhotosUI

struct ContentView: View {
    var body: some View {
        TabView {
            // Regular Retinopathy Analysis Tab
            RetinopathyAnalysisView()
                .tabItem {
                    Image(systemName: "stethoscope")
                    Text("Analysis")
                }
            
            // SHAP Visualization Tab
            SHAPView()
                .tabItem {
                    Image(systemName: "brain.head.profile")
                    Text("SHAP")
                }
            
            // Eye Vision Tests Tab
            EyeTestsView()
                .tabItem {
                    Image(systemName: "eye.fill")
                    Text("Eye Tests")
                }
        }
    }
}

struct RetinopathyAnalysisView: View {
    @StateObject private var predictor = RetinopathyPredictor()
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingCamera = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack {
                        Image(systemName: "stethoscope.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.red)
                        
                        Text("Diabetic Retinopathy")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("AI-powered retinal analysis")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    
                    // Image Display
                    if let selectedImage = selectedImage {
                        VStack {
                            Text("Fundus Image")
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
                                predictor.predict(image: image)
                            }
                        }) {
                            HStack {
                                if predictor.isAnalyzing {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "eye")
                                }
                                Text(predictor.isAnalyzing ? "Analyzing..." : "Analyze Image")
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(predictor.isAnalyzing ? Color.gray : Color.red)
                            .cornerRadius(12)
                        }
                        .disabled(predictor.isAnalyzing)
                    }
                    
                    // Results
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Analysis Results")
                            .font(.headline)
                        
                        Text(predictor.predictionText)
                            .font(.body)
                            .padding()
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(8)
                        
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
                        Text("About This Analysis")
                            .font(.headline)
                        
                        Text("This AI model analyzes fundus images to detect signs of diabetic retinopathy. Higher percentages indicate greater likelihood of the condition.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
                }
                .padding()
            }
            .navigationTitle("DR Analysis")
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

#Preview {
    ContentView()
}
