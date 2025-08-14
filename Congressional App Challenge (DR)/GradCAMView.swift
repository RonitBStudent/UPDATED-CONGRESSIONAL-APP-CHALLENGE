//
//  GradCAMView.swift
//  Congressional App Challenge (DR)
//
//  Created by Ronit B on 8/10/25.
//

import SwiftUI
import PhotosUI

struct GradCAMView: View {
    @StateObject private var predictor = GradCAMPredictor()
    @State private var selectedImage: UIImage?
    @State private var showingImagePicker = false
    @State private var showingCamera = false
    @State private var showingSourcePicker = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack {
                        Image(systemName: "eye.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text("GradCAM Analysis")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("Visual explanation of AI predictions")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    
                    // Image Display
                    if let gradcamImage = predictor.gradcamImage {
                        VStack {
                            Text("GradCAM Heatmap")
                                .font(.headline)
                                .padding(.bottom, 5)
                            
                            Image(uiImage: gradcamImage)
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
                                predictor.analyzeWithGradCAM(image: image)
                            }
                        }) {
                            HStack {
                                if predictor.isAnalyzing {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "brain.head.profile")
                                }
                                Text(predictor.isAnalyzing ? "Analyzing..." : "Generate GradCAM")
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(predictor.isAnalyzing ? Color.gray : Color.orange)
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
                        Text("About GradCAM")
                            .font(.headline)
                        
                        Text("GradCAM highlights the regions of the image that most influenced the AI's decision. Red/yellow areas indicate high importance for the prediction.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }
                .padding()
            }
            .navigationTitle("GradCAM")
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

// Image Picker for Photo Library
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .photoLibrary
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImage = image
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

// Camera Picker
struct CameraPicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .camera
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        
        init(_ parent: CameraPicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImage = image
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

#Preview {
    GradCAMView()
}
