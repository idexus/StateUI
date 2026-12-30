// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The extension's half of the stateui tool's API, held to the tool: every message the tool's recorded examples hold
// read by the extension's types and written back the same, and a real `stateui serve --stdio` answering through the
// extension's client. Runs in Node alone - npm run test:tooling.

import * as assert from "assert";
import { spawnSync } from "child_process";
import * as fs from "fs";
import * as os from "os";
import * as path from "path";
import { test } from "node:test";
import { allSkipped, failedPhases } from "../../Sources/Tooling/suiteResult";
import { Decoder, decode } from "../../Sources/Tooling/decoding";
import { encodeFrame, FrameReader } from "../../Sources/Tooling/frames";
import { pathToFileUri, ToolingClient, ToolRequestError } from "../../Sources/Tooling/client";
import { InitializeParameters, InitializeResult, methods, OperationEvent, OperationHandle } from "../../Sources/Tooling/protocol";

const repository = path.resolve(__dirname, "..", "..", "..", "..", "..");
const examples = path.join(repository, "tools", "StateUI.CLI", "exports", "protocol");

/** `value` as JSON with every object's keys sorted, so two writings of one value compare alike. */
function canonical(value: unknown): string {
    return JSON.stringify(value, (_key, field) => field && typeof field === "object" && !Array.isArray(field)
        ? Object.fromEntries(Object.entries(field).sort(([a], [b]) => a.localeCompare(b))) : field);
}

function roundTrip<T>(decoder: Decoder<T>, value: unknown, where: string): void {
    assert.strictEqual(canonical(decode(decoder, value)), canonical(value), `${where} is not read whole`);
}

test("every recorded example is read by the extension's types and written back the same", () => {
    const names = fs.readdirSync(examples).filter((file) => file.endsWith(".json")).map((file) => file.slice(0, -5));
    const methodNames = Object.keys(methods);
    for (const method of methodNames) {
        assert.ok(names.includes(method.replace("/", "-")), `${method} has no recorded example`);
    }
    for (const name of names) {
        const example = JSON.parse(fs.readFileSync(path.join(examples, `${name}.json`), "utf8"));
        if (name === "initialize") {
            roundTrip(InitializeParameters, example.request.params, name);
            roundTrip(InitializeResult, example.response.result, name);
        } else if (name === "operation-event") {
            roundTrip(OperationEvent, example.notification.params, name);
        } else if (["initialized", "exit", "shutdown"].includes(name)) {
            continue;
        } else {
            const method = methodNames.find((each) => each.replace("/", "-") === name);
            assert.ok(method, `${name} is no method the extension knows`);
            const declared = methods[method as keyof typeof methods];
            const { requestToken, ...params } = example.request.params ?? {};
            assert.strictEqual(typeof requestToken === "string", declared.kind === "mutation", `${name}'s token`);
            roundTrip(declared.params as Decoder<unknown>, params, `${name}'s request`);
            if (declared.kind === "query") {
                roundTrip(declared.result as Decoder<unknown>, example.response.result, `${name}'s answer`);
            } else {
                roundTrip(OperationHandle, example.response.result, `${name}'s handle`);
                roundTrip(declared.result as Decoder<unknown>, example.result, `${name}'s result`);
            }
        }
    }
});

test("a frame arriving a byte at a time is read once, whole, its length in bytes", () => {
    const reader = new FrameReader();
    const frames = Buffer.concat([encodeFrame({ text: "żółw 🐢" }), encodeFrame([1, 2])]);
    const read: unknown[] = [];
    for (const byte of frames) {
        read.push(...reader.take(Buffer.from([byte])));
    }
    assert.deepStrictEqual(read, [{ text: "żółw 🐢" }, [1, 2]]);
});

/** The tool built from this checkout, where Swift can build it. */
function builtTool(): string | undefined {
    const pkg = path.join(repository, "tools", "StateUI.CLI");
    if (spawnSync("swift", ["build", "--package-path", pkg, "--product", "stateui"], { stdio: "ignore" }).status !== 0) {
        return undefined;
    }
    const bin = spawnSync("swift", ["build", "--package-path", pkg, "--show-bin-path"], { encoding: "utf8" }).stdout.trim();
    const program = path.join(bin, process.platform === "win32" ? "stateui.exe" : "stateui");
    return fs.existsSync(program) ? program : undefined;
}

test("a folder the tool holds a connection for can be removed: the tool runs from outside it", async (context) => {
    const executable = builtTool();
    if (!executable) {
        context.skip("no Swift to build the tool");
        return;
    }
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "stateui-vscode-"));
    const client = await ToolingClient.start({ executable, folder, clientVersion: "test" });
    try {
        assert.strictEqual(client.initialized.workspace.uri, pathToFileUri(folder));
        fs.rmSync(folder, { recursive: true });
        assert.strictEqual(fs.existsSync(folder), false);
    } finally {
        await client.dispose();
    }
});

test("the extension's client speaks to the tool: queries, an operation's events and result, a refusal", async (context) => {
    const executable = builtTool();
    if (!executable) {
        context.skip("no Swift to build the tool");
        return;
    }
    const client = await ToolingClient.start({ executable, folder: repository, clientVersion: "test" });
    try {
        assert.strictEqual(client.initialized.apiVersion, "2.0");
        assert.strictEqual((await client.request("server/info", {})).server.name, "stateui");
        const project = await client.request("project/describe", {});
        assert.deepStrictEqual(project.applications.map((each) => each.name), ["Aura", "Gallery", "HelloWorld", "Notes", "PackLight", "Studio"]);

        const parent = fs.mkdtempSync(path.join(os.tmpdir(), "stateui-vscode-"));
        const events: string[] = [];
        const creation = await client.run("project/create",
            { name: "Notes", parentUri: pathToFileUri(parent), checkoutUri: pathToFileUri(repository) },
            { onEvent: ({ event }) => events.push(event.kind === "state" ? event.state : event.kind) });
        assert.deepStrictEqual(creation.project.applications.map((each) => each.name), ["Notes"]);
        assert.deepStrictEqual(events, ["running", "succeeded"]);

        const empty = fs.mkdtempSync(path.join(os.tmpdir(), "stateui-vscode-"));
        await assert.rejects(client.request("project/describe", { projectUri: pathToFileUri(empty) }), (error: unknown) =>
            error instanceof ToolRequestError && error.code === -32010 && error.tooling?.code === "PROJECT_NOT_FOUND");
    } finally {
        await client.dispose();
    }
});

test("the same tool discovers new tests and runs exactly the requested IDs", async (context) => {
    const executable = builtTool();
    if (!executable) {
        context.skip("no Swift to build the tool");
        return;
    }
    const folder = fs.mkdtempSync(path.join(os.tmpdir(), "stateui-case-"));
    const tests = path.join(folder, "Tests");
    fs.mkdirSync(tests);
    fs.writeFileSync(path.join(folder, "Package.swift"), `// swift-tools-version:6.4
import PackageDescription
let package = Package(name: "Desk", platforms: [.macOS("26.4")],
    targets: [.testTarget(name: "DeskTests", path: "Tests")])
`);
    const source = path.join(tests, "Draft.swift");
    const client = await ToolingClient.start({ executable, folder, clientVersion: "test" });
    try {
        fs.writeFileSync(source, "import XCTest\nfinal class DraftTests: XCTestCase { func testEmpty() {} }\n");
        const suite = (await client.request("tests/discover", {})).suites[0].id;
        const cases = async () => (await client.request("tests/discover", { suite })).tests ?? [];
        assert.strictEqual((await cases()).length, 1);
        fs.appendFileSync(source, "final class ExtraTests: XCTestCase { func testNew() {} }\n");
        const entries = await cases();
        assert.strictEqual(entries.length, 2);
        const id = entries.find(entry => entry.selectors.includes("ExtraTests/testNew"))!.id;
        const result = await client.run("tests/run", { suite, ids: [id] }, {});
        assert.deepStrictEqual(result.selected, [id]);
        assert.deepStrictEqual(result.phases, [{ name: id, status: "passed" }]);
        fs.appendFileSync(source, `final class OmittedTests: XCTestCase {
            func testSkipped() throws { throw XCTSkip("unavailable") }
        }
        import Testing
        struct OptionalTests { @Test(.disabled("unavailable")) func omitted() {} }
        `);
        const skipped = (await cases()).filter(entry => /OmittedTests|OptionalTests/.test(entry.id)).map(entry => entry.id);
        assert.strictEqual(skipped.length, 2);
        const only = await client.run("tests/run", { suite, ids: skipped }, {});
        assert.deepStrictEqual(only.phases, skipped.map(name => ({ name, status: "skipped" })));
        assert.ok(allSkipped(only));
        const mixed = await client.run("tests/run", { suite, ids: [id, ...skipped] }, {});
        assert.deepStrictEqual(failedPhases(mixed), []);
        assert.ok(!allSkipped(mixed));
        assert.deepStrictEqual(mixed.phases.filter(phase => phase.status === "skipped"), only.phases);
        await assert.rejects(client.run("tests/run", { suite, selectors: ["ExtraTests", "MissingTests"] }, {}));
    } finally {
        await client.dispose();
        fs.rmSync(folder, { recursive: true, force: true });
    }
});
