//
//  EyeTestsView.swift
//  Congressional App Challenge (DR)
//
//  Created by GitHub Copilot on 9/7/25.
//

import SwiftUI

struct EyeTestsView: View {
    @State private var selectedTest: TestType = .visualAcuity
    @State private var currentTestStep = 0
    @State private var testResults: [String: String] = [:]
    @State private var showingResults = false
    @State private var isTestActive = false
    
    enum TestType: String, CaseIterable {
        case visualAcuity = "Visual Acuity"
        case colorBlind = "Color Blindness"
        case astigmatism = "Astigmatism"
        case contrastSensitivity = "Contrast Sensitivity"
        case peripheralVision = "Peripheral Vision"
        case amslerGrid = "Amsler Grid"
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header - only show when not in test
                if !isTestActive {
                    VStack {
                        Image(systemName: "eye.fill")
                            .font(.system(size: 50))
                            .foregroundColor(.blue)
                        
                        Text("Eye Vision Tests")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("Comprehensive vision screening")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.blue.opacity(0.1))
                }
                
                // Test Selection
                if !isTestActive {
                    ScrollView {
                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: 16) {
                            ForEach(TestType.allCases, id: \.self) { test in
                                TestCard(
                                    test: test,
                                    isSelected: selectedTest == test,
                                    action: {
                                        selectedTest = test
                                        startTest()
                                    }
                                )
                            }
                        }
                        .padding()
                        
                        // Results Summary
                        if !testResults.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Previous Results")
                                    .font(.headline)
                                    .padding(.horizontal)
                                
                                ForEach(Array(testResults.keys.sorted()), id: \.self) { key in
                                    HStack {
                                        Text(key)
                                            .font(.subheadline)
                                        Spacer()
                                        Text(testResults[key] ?? "")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal)
                                    .padding(.vertical, 4)
                                    .background(Color.gray.opacity(0.1))
                                    .cornerRadius(8)
                                    .padding(.horizontal)
                                }
                            }
                            .padding(.top)
                        }
                    }
                } else {
                    // Active Test View
                    currentTestView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationTitle(isTestActive ? selectedTest.rawValue : "Vision Tests")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(isTestActive)
            .toolbar {
                if isTestActive {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Cancel") {
                            endTest()
                        }
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private var currentTestView: some View {
        switch selectedTest {
        case .visualAcuity:
            VisualAcuityTest(
                currentStep: $currentTestStep,
                onComplete: { result in
                    testResults[selectedTest.rawValue] = result
                    endTest()
                }
            )
        case .colorBlind:
            ColorBlindnessTest(
                currentStep: $currentTestStep,
                onComplete: { result in
                    testResults[selectedTest.rawValue] = result
                    endTest()
                }
            )
        case .astigmatism:
            AstigmatismTest(
                currentStep: $currentTestStep,
                onComplete: { result in
                    testResults[selectedTest.rawValue] = result
                    endTest()
                }
            )
        case .contrastSensitivity:
            ContrastSensitivityTest(
                currentStep: $currentTestStep,
                onComplete: { result in
                    testResults[selectedTest.rawValue] = result
                    endTest()
                }
            )
        case .peripheralVision:
            PeripheralVisionTest(
                currentStep: $currentTestStep,
                onComplete: { result in
                    testResults[selectedTest.rawValue] = result
                    endTest()
                }
            )
        case .amslerGrid:
            AmslerGridTest(
                currentStep: $currentTestStep,
                onComplete: { result in
                    testResults[selectedTest.rawValue] = result
                    endTest()
                }
            )
        }
    }
    
    private func startTest() {
        currentTestStep = 0
        isTestActive = true
    }
    
    private func endTest() {
        isTestActive = false
        currentTestStep = 0
    }
}

struct TestCard: View {
    let test: EyeTestsView.TestType
    let isSelected: Bool
    let action: () -> Void
    
    private var testIcon: String {
        switch test {
        case .visualAcuity: return "eye.trianglebadge.exclamationmark"
        case .colorBlind: return "paintpalette"
        case .astigmatism: return "circle.grid.cross"
        case .contrastSensitivity: return "circle.lefthalf.striped.horizontal"
        case .peripheralVision: return "eye.circle"
        case .amslerGrid: return "grid"
        }
    }
    
    private var testDescription: String {
        switch test {
        case .visualAcuity: return "Test sharpness of vision"
        case .colorBlind: return "Detect color vision deficiency"
        case .astigmatism: return "Check for astigmatism"
        case .contrastSensitivity: return "Measure contrast perception"
        case .peripheralVision: return "Test side vision"
        case .amslerGrid: return "Check for macular degeneration"
        }
    }
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: testIcon)
                    .font(.system(size: 30))
                    .foregroundColor(.blue)
                
                Text(test.rawValue)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                
                Text(testDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.blue.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.blue, lineWidth: isSelected ? 2 : 1)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Visual Acuity Test
struct VisualAcuityTest: View {
    @Binding var currentStep: Int
    let onComplete: (String) -> Void
    
    @State private var correctAnswers = 0
    @State private var currentLine = 0
    @State private var selectedLetter = ""
    
    private let acuityLines = [
        ("E", 60), // 20/200
        ("F P", 40), // 20/100
        ("T O Z", 30), // 20/70
        ("L P E D", 25), // 20/50
        ("F E D F C Z P", 20), // 20/40
        ("F P T O Z L P E D", 15), // 20/30
        ("P E Z O L C F T D", 12), // 20/25
        ("E D F C Z P L O T Z D", 10) // 20/20
    ]
    
    var body: some View {
        VStack(spacing: 30) {
            VStack {
                Text("Visual Acuity Test")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Step \(currentStep + 1) of \(acuityLines.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("Read the letters below")
                    .font(.subheadline)
                    .padding(.top, 5)
            }
            
            Spacer()
            
            if currentStep < acuityLines.count {
                VStack(spacing: 20) {
                    Text(acuityLines[currentStep].0)
                        .font(.system(size: CGFloat(acuityLines[currentStep].1), weight: .bold, design: .monospaced))
                        .foregroundColor(.black)
                    
                    Text("20/\(200 - currentStep * 20)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            VStack(spacing: 15) {
                HStack(spacing: 20) {
                    Button("Can read clearly") {
                        correctAnswers += 1
                        nextStep()
                    }
                    .buttonStyle(TestButtonStyle(color: .green))
                    
                    Button("Cannot read clearly") {
                        nextStep()
                    }
                    .buttonStyle(TestButtonStyle(color: .red))
                }
                
                Button("Skip this line") {
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .gray))
            }
            .padding()
        }
        .padding()
    }
    
    private func nextStep() {
        if currentStep < acuityLines.count - 1 {
            currentStep += 1
        } else {
            let vision = calculateVision()
            onComplete(vision)
        }
    }
    
    private func calculateVision() -> String {
        let percentage = (Double(correctAnswers) / Double(acuityLines.count)) * 100.0
        let visionLevel = 200 - (correctAnswers * 20)
        return "20/\(max(visionLevel, 20)) (\(Int(percentage))% accuracy)"
    }
}

// MARK: - Color Blindness Test
struct ColorBlindnessTest: View {
    @Binding var currentStep: Int
    let onComplete: (String) -> Void
    
    @State private var correctAnswers = 0
    @State private var currentPlate = 0
    
    private let colorPlates = [
        (number: "12", type: "Normal vision test"),
        (number: "8", type: "Red-green color blindness"),
        (number: "29", type: "Red-green color blindness"),
        (number: "5", type: "Red-green color blindness"),
        (number: "3", type: "Red-green color blindness"),
        (number: "15", type: "Blue-yellow color blindness"),
        (number: "74", type: "Blue-yellow color blindness")
    ]
    
    var body: some View {
        VStack(spacing: 30) {
            VStack {
                Text("Color Blindness Test")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Plate \(currentStep + 1) of \(colorPlates.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("What number do you see?")
                    .font(.subheadline)
                    .padding(.top, 5)
            }
            
            Spacer()
            
            if currentStep < colorPlates.count {
                VStack(spacing: 20) {
                    // Simulated Ishihara plate
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: currentStep % 2 == 0 ?
                                        [.red.opacity(0.3), .green.opacity(0.3)] :
                                        [.blue.opacity(0.3), .yellow.opacity(0.3)],
                                    center: .center,
                                    startRadius: 10,
                                    endRadius: 100
                                )
                            )
                            .frame(width: 200, height: 200)
                        
                        Text(colorPlates[currentStep].number)
                            .font(.system(size: 60, weight: .bold))
                            .foregroundColor(currentStep % 2 == 0 ? .green : .blue)
                            .opacity(0.7)
                    }
                    
                    Text(colorPlates[currentStep].type)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            VStack(spacing: 15) {
                HStack(spacing: 15) {
                    ForEach(["12", "8", "29", "5", "3", "15", "74"], id: \.self) { number in
                        Button(number) {
                            checkAnswer(number)
                        }
                        .buttonStyle(TestButtonStyle(color: .blue))
                    }
                }
                
                Button("Cannot see any number") {
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .gray))
            }
            .padding()
        }
        .padding()
    }
    
    private func checkAnswer(_ answer: String) {
        if currentStep < colorPlates.count && answer == colorPlates[currentStep].number {
            correctAnswers += 1
        }
        nextStep()
    }
    
    private func nextStep() {
        if currentStep < colorPlates.count - 1 {
            currentStep += 1
        } else {
            let result = analyzeColorVision()
            onComplete(result)
        }
    }
    
    private func analyzeColorVision() -> String {
        let percentage = (Double(correctAnswers) / Double(colorPlates.count)) * 100
        if percentage >= 85 {
            return "Normal color vision (\(Int(percentage))%)"
        } else if percentage >= 60 {
            return "Mild color vision deficiency (\(Int(percentage))%)"
        } else {
            return "Significant color vision deficiency (\(Int(percentage))%)"
        }
    }
}

// MARK: - Astigmatism Test
struct AstigmatismTest: View {
    @Binding var currentStep: Int
    let onComplete: (String) -> Void
    
    @State private var responses: [String] = []
    
    private let testAngles = [0, 45, 90, 135]
    
    var body: some View {
        VStack(spacing: 30) {
            VStack {
                Text("Astigmatism Test")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Step \(currentStep + 1) of \(testAngles.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("Do all lines appear equally dark and sharp?")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.top, 5)
            }
            
            Spacer()
            
            if currentStep < testAngles.count {
                ZStack {
                    ForEach(0..<12, id: \.self) { i in
                        Rectangle()
                            .fill(Color.black)
                            .frame(width: 2, height: 150)
                            .rotationEffect(.degrees(Double(i) * 15))
                    }
                }
                .frame(width: 200, height: 200)
            }
            
            Spacer()
            
            VStack(spacing: 15) {
                Button("All lines appear equal") {
                    responses.append("Normal")
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .green))
                
                Button("Some lines appear darker/sharper") {
                    responses.append("Possible astigmatism")
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .orange))
                
                Button("Lines appear very different") {
                    responses.append("Likely astigmatism")
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .red))
            }
            .padding()
        }
        .padding()
    }
    
    private func nextStep() {
        if currentStep < testAngles.count - 1 {
            currentStep += 1
        } else {
            let result = analyzeAstigmatism()
            onComplete(result)
        }
    }
    
    private func analyzeAstigmatism() -> String {
        let astigmatismCount = responses.filter { $0.contains("astigmatism") }.count
        if astigmatismCount == 0 {
            return "No signs of astigmatism"
        } else if astigmatismCount <= 2 {
            return "Mild astigmatism possible"
        } else {
            return "Significant astigmatism likely"
        }
    }
}

// MARK: - Contrast Sensitivity Test
struct ContrastSensitivityTest: View {
    @Binding var currentStep: Int
    let onComplete: (String) -> Void
    
    @State private var correctAnswers = 0
    private let contrastLevels = [0.8, 0.6, 0.4, 0.2, 0.1, 0.05]
    
    var body: some View {
        VStack(spacing: 30) {
            VStack {
                Text("Contrast Sensitivity Test")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Level \(currentStep + 1) of \(contrastLevels.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("Can you see the circle?")
                    .font(.subheadline)
                    .padding(.top, 5)
            }
            
            Spacer()
            
            if currentStep < contrastLevels.count {
                ZStack {
                    Rectangle()
                        .fill(Color.gray.opacity(0.5))
                        .frame(width: 300, height: 200)
                    
                    Circle()
                        .fill(Color.black.opacity(contrastLevels[currentStep]))
                        .frame(width: 80, height: 80)
                }
                .cornerRadius(12)
            }
            
            Spacer()
            
            VStack(spacing: 15) {
                Button("Yes, I can see it clearly") {
                    correctAnswers += 1
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .green))
                
                Button("I can barely see it") {
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .orange))
                
                Button("No, I cannot see it") {
                    nextStep()
                }
                .buttonStyle(TestButtonStyle(color: .red))
            }
            .padding()
        }
        .padding()
    }
    
    private func nextStep() {
        if currentStep < contrastLevels.count - 1 {
            currentStep += 1
        } else {
            let result = analyzeContrastSensitivity()
            onComplete(result)
        }
    }
    
    private func analyzeContrastSensitivity() -> String {
        let percentage = (Double(correctAnswers) / Double(contrastLevels.count)) * 100
        if percentage >= 80 {
            return "Excellent contrast sensitivity (\(Int(percentage))%)"
        } else if percentage >= 60 {
            return "Good contrast sensitivity (\(Int(percentage))%)"
        } else if percentage >= 40 {
            return "Reduced contrast sensitivity (\(Int(percentage))%)"
        } else {
            return "Poor contrast sensitivity (\(Int(percentage))%)"
        }
    }
}

// MARK: - Peripheral Vision Test
struct PeripheralVisionTest: View {
    @Binding var currentStep: Int
    let onComplete: (String) -> Void
    
    @State private var dotVisible = false
    @State private var dotPosition = CGPoint.zero
    @State private var detectedDots = 0
    @State private var totalDots = 8
    @State private var testStarted = false
    @State private var showInstructions = true
    @State private var currentDotIndex = 0
    
    var body: some View {
        VStack(spacing: 30) {
            VStack {
                Text("Peripheral Vision Test")
                    .font(.title2)
                    .fontWeight(.bold)
                
                if showInstructions {
                    VStack(spacing: 10) {
                        Text("Instructions:")
                            .font(.headline)
                        
                        Text("1. Keep your eyes focused on the red cross in the center")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                        
                        Text("2. When you see a blue dot appear, tap anywhere on the screen")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                        
                        Text("3. Do NOT move your eyes to look at the dots")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.red)
                    }
                } else {
                    Text("Look at the center cross and tap when you see a dot")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                }
            }
            
            if showInstructions {
                Button("Start Test") {
                    showInstructions = false
                    startPeripheralTest()
                }
                .buttonStyle(TestButtonStyle(color: .blue))
            } else {
                GeometryReader { geometry in
                    ZStack {
                        Rectangle()
                            .fill(Color.white)
                            .frame(width: geometry.size.width, height: 300)
                            .border(Color.gray, width: 1)
                        
                        // Center cross
                        VStack {
                            Rectangle()
                                .fill(Color.red)
                                .frame(width: 3, height: 25)
                            Rectangle()
                                .fill(Color.red)
                                .frame(width: 25, height: 3)
                                .offset(y: -14)
                        }
                        
                        // Peripheral dot
                        if dotVisible {
                            Circle()
                                .fill(Color.blue)
                                .frame(width: 12, height: 12)
                                .position(dotPosition)
                                .animation(.easeInOut(duration: 0.2), value: dotVisible)
                        }
                    }
                    .onTapGesture {
                        if dotVisible {
                            detectedDots += 1
                            hideDot()
                        }
                    }
                }
                .frame(height: 300)
                
                VStack(spacing: 10) {
                    Text("Detected: \(detectedDots)/\(currentDotIndex)")
                        .font(.headline)
                    
                    Text("Focus on the red cross!")
                        .font(.caption)
                        .foregroundColor(.red)
                    
                    if currentDotIndex >= totalDots {
                        Button("Complete Test") {
                            let result = analyzePeripheralVision()
                            onComplete(result)
                        }
                        .buttonStyle(TestButtonStyle(color: .green))
                    }
                }
                .padding()
            }
            
            Spacer()
        }
        .padding()
    }
    
    private func startPeripheralTest() {
        testStarted = true
        currentDotIndex = 0
        detectedDots = 0
        showNextDot()
    }
    
    private func showNextDot() {
        guard currentDotIndex < totalDots else {
            return
        }
        
        // Wait a random interval between 1-3 seconds
        let delay = Double.random(in: 1.0...3.0)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            let angles = [0, 45, 90, 135, 180, 225, 270, 315]
            let radius: CGFloat = 120
            let angleInDegrees = Double(angles[currentDotIndex % angles.count])
            let angleInRadians = angleInDegrees * Double.pi / 180.0
            
            dotPosition = CGPoint(
                x: 150.0 + radius * CGFloat(cos(angleInRadians)),
                y: 150.0 + radius * CGFloat(sin(angleInRadians))
            )
            
            dotVisible = true
            currentDotIndex += 1
            
            // Hide dot after 1.5 seconds if not tapped
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if dotVisible {
                    hideDot()
                }
            }
        }
    }
    
    private func hideDot() {
        dotVisible = false
        
        // Show next dot if test isn't complete
        if currentDotIndex < totalDots {
            showNextDot()
        }
    }
    
    private func analyzePeripheralVision() -> String {
        let percentage = (Double(detectedDots) / Double(totalDots)) * 100
        if percentage >= 75 {
            return "Normal peripheral vision (\(Int(percentage))%)"
        } else if percentage >= 50 {
            return "Reduced peripheral vision (\(Int(percentage))%)"
        } else {
            return "Significant peripheral vision loss (\(Int(percentage))%)"
        }
    }
}

// MARK: - Amsler Grid Test
struct AmslerGridTest: View {
    @Binding var currentStep: Int
    let onComplete: (String) -> Void
    
    @State private var hasDistortions = false
    @State private var hasMissingAreas = false
    @State private var hasBlurryAreas = false
    
    var body: some View {
        VStack(spacing: 30) {
            VStack {
                Text("Amsler Grid Test")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Cover one eye and look at the center dot")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.top, 5)
            }
            
            Spacer()
            
            VStack(spacing: 20) {
                // Amsler Grid
                ZStack {
                    VStack(spacing: 0) {
                        ForEach(0..<20, id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(0..<20, id: \.self) { col in
                                    Rectangle()
                                        .stroke(Color.black, lineWidth: 1)
                                        .frame(width: 10, height: 10)
                                }
                            }
                        }
                    }
                    
                    // Center dot
                    Circle()
                        .fill(Color.red)
                        .frame(width: 6, height: 6)
                }
                .frame(width: 200, height: 200)
                .background(Color.white)
                
                Text("Look at the red dot. Do you notice any:")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
            }
            
            Spacer()
            
            VStack(spacing: 15) {
                Toggle("Wavy or distorted lines", isOn: $hasDistortions)
                    .padding(.horizontal)
                
                Toggle("Missing or dark areas", isOn: $hasMissingAreas)
                    .padding(.horizontal)
                
                Toggle("Blurry or hazy areas", isOn: $hasBlurryAreas)
                    .padding(.horizontal)
                
                Button("Complete Test") {
                    let result = analyzeAmslerGrid()
                    onComplete(result)
                }
                .buttonStyle(TestButtonStyle(color: .blue))
                .padding(.top)
            }
            .padding()
        }
        .padding()
    }
    
    private func analyzeAmslerGrid() -> String {
        let issues = [hasDistortions, hasMissingAreas, hasBlurryAreas].filter { $0 }.count
        
        switch issues {
        case 0:
            return "Normal macular function"
        case 1:
            return "Mild macular changes detected"
        case 2:
            return "Moderate macular changes detected"
        case 3:
            return "Significant macular changes detected"
        default:
            return "Assessment complete"
        }
    }
}

// MARK: - Test Button Style
struct TestButtonStyle: ButtonStyle {
    let color: Color
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(color)
                    .opacity(configuration.isPressed ? 0.8 : 1.0)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

#Preview {
    EyeTestsView()
}
