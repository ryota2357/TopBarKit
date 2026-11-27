import Foundation

enum BarCommand: Equatable {
    case run
    case trigger(name: String, values: [String: String])
    case quit
    case version
    case help

    struct UsageError: Error {
        let message: String
    }

    static func usage(programName: String) -> String {
        """
        usage: \(programName)
                 Run the bar, replacing an instance that is already running.
               \(programName) trigger <name> [<key>=<value> ...] [--env <variable> ...]
                 Send a trigger to the running bar.
               \(programName) quit
                 Quit the running bar.
               \(programName) --version
                 Print version information.
               \(programName) --help
                 Show this help.
        """
    }

    init(arguments: [String], environment: [String: String]) throws(UsageError) {
        if arguments.contains("-h") || arguments.contains("--help") {
            self = .help
            return
        }
        guard let subcommand = arguments.first else {
            self = .run
            return
        }
        let rest = arguments.dropFirst()
        switch subcommand {
        case "trigger":
            self = try Self.parseTrigger(rest, environment: environment)
        case "quit" where rest.isEmpty:
            self = .quit
        case "-V" where rest.isEmpty,
            "--version" where rest.isEmpty,
            "version" where rest.isEmpty:
            self = .version
        case "help" where rest.isEmpty:
            self = .help
        default:
            throw UsageError(message: "unexpected arguments: \(arguments.joined(separator: " "))")
        }
    }

    private static func parseTrigger(
        _ arguments: ArraySlice<String>,
        environment: [String: String]
    ) throws(UsageError) -> BarCommand {
        guard let name = arguments.first, !name.isEmpty, !name.hasPrefix("-") else {
            throw UsageError(message: "trigger: missing <name>")
        }
        var values: [String: String] = [:]
        var rest = arguments.dropFirst()
        while let argument = rest.popFirst() {
            if argument == "--env" || argument.hasPrefix("--env=") {
                let variable = argument == "--env" ? rest.popFirst() : String(argument.dropFirst("--env=".count))
                guard let variable, !variable.isEmpty, !variable.hasPrefix("-") else {
                    throw UsageError(message: "trigger: --env needs a variable name")
                }
                if let value = environment[variable] {
                    values[variable] = value
                }
            } else if argument.hasPrefix("-") {
                throw UsageError(message: "trigger: unknown option '\(argument)'")
            } else if let pair = keyValuePair(argument) {
                values[pair.key] = pair.value
            } else {
                throw UsageError(message: "trigger: expected <key>=<value> or --env <variable>, got '\(argument)'")
            }
        }
        return .trigger(name: name, values: values)
    }

    private static func keyValuePair(_ argument: String) -> (key: String, value: String)? {
        guard let separator = argument.firstIndex(of: "="), separator != argument.startIndex else {
            return nil
        }
        return (String(argument[..<separator]), String(argument[argument.index(after: separator)...]))
    }
}
