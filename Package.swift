// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "OpenCodingDesktopPet",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "OpenCodingDesktopPet", targets: ["OpenCodingDesktopPet"]),
        .executable(name: "petctl", targets: ["PetCtl"]),
        .library(name: "OpenCodingDesktopPetCore", targets: ["OpenCodingDesktopPetCore"])
    ],
    targets: [
        .executableTarget(
            name: "OpenCodingDesktopPet",
            dependencies: ["OpenCodingDesktopPetCore"]
        ),
        .executableTarget(
            name: "PetCtl",
            dependencies: ["OpenCodingDesktopPetCore"]
        ),
        .target(
            name: "OpenCodingDesktopPetCore",
            swiftSettings: [
                .unsafeFlags(["-disable-dynamic-actor-isolation"])
            ]
        ),
        .testTarget(
            name: "OpenCodingDesktopPetTests",
            dependencies: ["OpenCodingDesktopPetCore"],
            resources: [.copy("Fixtures")]
        )
    ]
)
