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
            || text.contains("sudo rm -rf")
            || text.contains("kubectl delete")
            || text.contains("terraform destroy")
            || text.contains("terraform apply")
            || text.contains("docker system prune")
            || text.contains("drop database")
            || text.contains("truncate table")
        {
            return .remoteRisk
        }
        if text.hasPrefix("git push")
            || text.contains(" npm publish")
            || text.hasPrefix("npm publish")
            || text.contains(" pnpm publish")
            || text.hasPrefix("pnpm publish")
            || text.contains(" yarn publish")
            || text.hasPrefix("yarn publish")
            || text.contains(" deploy")
            || text.hasPrefix("deploy")
            || text.contains("release")
            || text.contains("vercel --prod")
            || text.contains("wrangler deploy")
        {
            return .shipping
        }
        if text == "test"
            || text.hasSuffix(" test")
            || text.contains(" test ")
            || text.contains("pytest")
            || text.contains("vitest")
            || text.contains("jest")
            || text.contains("playwright test")
            || text.contains("xctest")
            || text.contains("swift test")
            || text.contains("go test")
            || text.contains("cargo test")
        {
            return .testing
        }
        if text == "build"
            || text.hasSuffix(" build")
            || text.contains(" build ")
            || text.contains("xcodebuild")
            || text.contains("go build")
            || text.contains("swift build")
            || text.contains("cargo build")
            || text.contains("tsc")
            || text.contains("typecheck")
        {
            return .building
        }
        if text == "install"
            || text.hasSuffix(" install")
            || text.contains(" install ")
            || text.contains("go mod download")
            || text.contains("bundle install")
            || text.contains("pip install")
            || text.contains("uv sync")
            || text.contains("cargo fetch")
        {
            return .installing
        }
        if text.contains(" lint")
            || text.hasSuffix("lint")
            || text.contains("eslint")
            || text.contains("ruff")
            || text.contains("swiftlint")
            || text.contains("prettier --check")
            || text.contains("mypy")
        {
            return .linting
        }
        if text.hasPrefix("git ") {
            return .gitReviewing
        }
        return .runningCommand
    }
}
