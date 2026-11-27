import Testing

@testable import TopBarKit

@Suite struct BarCommandTests {
    @Test(arguments: [("k=a=b", "a=b"), ("k=", "")])
    func `splits trigger value on the first equals sign`(argument: String, value: String) throws {
        let command = try BarCommand(arguments: ["trigger", "foo", argument], environment: [:])
        #expect(command == .trigger(name: "foo", values: ["k": value]))
    }

    @Test(arguments: [
        (["k=1", "k=2"], [:] as [String: String], ["k": "2"]),
        (["VAR=1", "--env", "VAR"], ["VAR": "2"], ["VAR": "2"]),
    ])
    func `last value wins for duplicate keys`(
        arguments: [String],
        environment: [String: String],
        expected: [String: String]
    ) throws {
        let command = try BarCommand(arguments: ["trigger", "foo"] + arguments, environment: environment)
        #expect(command == .trigger(name: "foo", values: expected))
    }

    @Test(arguments: [["--env", "VAR"], ["--env=VAR"]])
    func `accepts --env VAR and --env=VAR`(option: [String]) throws {
        let command = try BarCommand(arguments: ["trigger", "foo"] + option, environment: ["VAR": "v"])
        #expect(command == .trigger(name: "foo", values: ["VAR": "v"]))
    }

    @Test func `unset --env variable does not overwrite an earlier value`() throws {
        let command = try BarCommand(arguments: ["trigger", "foo", "VAR=v", "--env", "VAR"], environment: [:])
        #expect(command == .trigger(name: "foo", values: ["VAR": "v"]))
    }

    @Test(arguments: ["-h", "--help"])
    func `help flag takes precedence anywhere in arguments`(flag: String) throws {
        let command = try BarCommand(arguments: ["trigger", "foo", flag], environment: [:])
        #expect(command == .help)
    }

    @Test(arguments: [["--env"], ["--env="], ["--env", "-x"], ["--env=-x"]])
    func `rejects --env without a variable name`(option: [String]) {
        #expect(throws: BarCommand.UsageError.self) {
            try BarCommand(arguments: ["trigger", "foo"] + option, environment: [:])
        }
    }

    @Test(arguments: ["--foo=bar", "-x=1", "=v"])
    func `rejects unknown options and empty keys`(argument: String) {
        #expect(throws: BarCommand.UsageError.self) {
            try BarCommand(arguments: ["trigger", "foo", argument], environment: [:])
        }
    }
}
