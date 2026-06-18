import Foundation

public struct CommandClassifier {
    public init() {}

    public func classify(_ command: String) -> SemanticActivity {
        let text = command.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if text.contains("push --force")
            || text.contains("push -f")
            || text.hasPrefix("ssh ")
            || text.contains(" rm -rf")
            || text.hasPrefix("rm -rf")
        {
            return .remoteRisk
        }
        if text == "test"
            || text.hasSuffix(" test")
            || text.contains(" test ")
            || text.contains("pytest")
            || text.contains("vitest")
            || text.contains("xctest")
        {
            return .testing
        }
        if text == "build"
            || text.hasSuffix(" build")
            || text.contains(" build ")
            || text.contains("xcodebuild")
            || text.contains("go build")
            || text.contains("swift build")
        {
            return .building
        }
        if text == "install"
            || text.hasSuffix(" install")
            || text.contains(" install ")
            || text.contains("go mod download")
            || text.contains("bundle install")
        {
            return .installing
        }
        if text.contains(" lint") || text.hasSuffix("lint") {
            return .linting
        }
        if text.hasPrefix("git ") {
            return .gitReviewing
        }
        return .runningCommand
    }
}
