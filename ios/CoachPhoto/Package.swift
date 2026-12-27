// swift-tools-version:5.9
// Sert uniquement à tester le moteur sans iPhone : `swift test`. L'app se compile avec CoachPhoto.xcodeproj.
import PackageDescription
let package = Package(
    name: "Moteur",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(name: "Moteur", path: "CoachPhoto/Moteur"),
        .testTarget(name: "MoteurTests", dependencies: ["Moteur"], path: "Tests/MoteurTests", exclude: ["faux_canon.py", "exemple.jpg"]),
    ]
)
