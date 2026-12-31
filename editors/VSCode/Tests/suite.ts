// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The integration suite, run inside VS Code by Tests/run.ts.
//
// The editor's host is asked of the LANGUAGE SERVER, which cannot be faked: the
// application's code under `#if UIKIT` resolves only while SourceKit-LSP indexes
// it with the trait UIKit, a head - a package of its own - resolves as its host,
// and a symbol under no condition resolves in every mode - which is what tells
// "not this host" from "not ready yet".

import { execSync, spawn } from "child_process";
import * as fs from "fs";
import * as os from "os";
import * as path from "path";
import * as vscode from "vscode";
import { Application, applicationsOf, folderHolding, hasHead, readApplications } from "../Sources/applications";
import { Configuration, configurations, debugConfiguration, runPlace, StateUIDebugConfigurationProvider } from "../Sources/debug";
import { selectedApplication, selectedHost, offeredHosts } from "../Sources/choices";
import { androidDeviceOf, deviceAmong } from "../Sources/devices";
import { browserOf } from "../Sources/browsers";
import { simulatorForSuites, uiKitDeviceOf } from "../Sources/uiKitDevices";
import { applyEditorMode, buildingCommand, otherHostsExcluded, restartServer, serverConfig, serverSettings } from "../Sources/editorMode";
import { machineOf } from "../Sources/machines";
import { availableHosts, describe, Host, HostDescription, hosts, placeOf, reconsidered, worksAnew } from "../Sources/hosts";
import { StateUIApi } from "../Sources/extension";
import { editorCommandLine, hasExtensionSources } from "../Sources/reinstall";
import { failedPhases } from "../Sources/Tooling/suiteResult";
import { conformanceRequest } from "../Sources/conformance";
import { Architecture, packageDestination, toolArchitecture, windowsArchitecture } from "../Sources/packaging";
import {
    atLeast, checkedPythonIn, debuggerFinding, Finding, lldbDapFailure, report, wasmDebuggingFinding,
} from "../Sources/toolchain";
import { pathToFileUri, ToolingClient } from "../Sources/Tooling/client";
import { BuildResult, DebugDescriptor, HostPlace, TestSuiteDescription } from "../Sources/Tooling/protocol";
import { locateTool } from "../Sources/Tooling/locate";

const started = Date.now();

function say(line: string): void {
    const stamped = `[${Math.round((Date.now() - started) / 1000)}s] ${line}\n`;
    const file = process.env.STATEUI_TEST_RESULTS;
    if (file) {
        fs.appendFileSync(file, stamped);
    }
}

async function resolves(file: string, needle: string, after?: string): Promise<boolean> {
    const document = await vscode.workspace.openTextDocument(file);
    await vscode.window.showTextDocument(document, { preview: false });
    const text = document.getText();
    const from = after ? text.indexOf(after) : 0;
    const at = text.indexOf(needle, from);
    if (from < 0 || at < 0) {
        throw new Error(`${needle} is not in ${file}`);
    }

    const found = await vscode.commands.executeCommand<unknown[]>(
        "vscode.executeDefinitionProvider", document.uri, document.positionAt(at + 1));
    return (found?.length ?? 0) > 0;
}

// The line the definition of `needle` in `file` - asked `offset` characters into it - stands on; none where none is found.
async function definitionLine(file: string, needle: string, offset: number): Promise<number | undefined> {
    const document = await vscode.workspace.openTextDocument(file);
    await vscode.window.showTextDocument(document, { preview: false });
    const at = document.getText().indexOf(needle);
    if (at < 0) {
        throw new Error(`${needle} is not in ${file}`);
    }
    const found = await vscode.commands.executeCommand<(vscode.Location | vscode.LocationLink)[]>(
        "vscode.executeDefinitionProvider", document.uri, document.positionAt(at + offset));
    const first = found?.[0];
    return first === undefined ? undefined : "targetUri" in first ? first.targetRange.start.line : first.range.start.line;
}

// A probe that throws has not yet seen it: a request the language server's restart rejected is asked again.
async function until(what: string, probe: () => Promise<boolean>, seconds: number): Promise<void> {
    const deadline = Date.now() + seconds * 1000;
    let refused: unknown;
    while (Date.now() < deadline) {
        try {
            if (await probe()) {
                say(`ok   ${what}`);
                return;
            }
        } catch (error) {
            refused = error;
        }
        await new Promise((resume) => setTimeout(resume, 5000));
    }
    throw new Error(`timed out after ${seconds}s: ${what}${refused ? ` - last refused: ${String(refused)}` : ""}`);
}

function check(what: string, value: boolean): void {
    say(`${value ? "ok  " : "FAIL"} ${what}`);
    if (!value) {
        throw new Error(what);
    }
}

export async function run(): Promise<void> {
    try {
        const root = vscode.workspace.workspaceFolders![0];
        const gallery = path.join(root.uri.fsPath, "apps", "Gallery");
        const plain = path.join(gallery, "Sources", "Samples", "BasicInput", "SliderSample.swift");
        // A head's own view resolves in its own package, the head's index written as the editor works as its host. The
        // light theme's sidebar is declared under `#if APPKIT` and under its `#else`, and used past both: the use
        // resolves to the one the trait compiled - a member under an inactive `#if` resolves all the same, through its
        // type, so where a use lands tells the trait, never whether one resolves.
        const appKitHead = (): Promise<boolean> =>
            resolves(path.join(gallery, "Platforms", "AppKit", "Host", "GalleryControls.swift"), "MetalCube3DView.register");
        const uiKitHead = (): Promise<boolean> =>
            resolves(path.join(gallery, "Platforms", "UIKit", "Host", "GalleryControls.swift"), "MetalCube3DView.register");
        const looks = path.join(gallery, "Sources", "Gallery", "Looks.swift");
        const looksLines = fs.readFileSync(looks, "utf8").split("\n");
        const appKitSidebar = looksLines.findIndex((line) => line.includes("let sidebar = SurfaceLook(material: .glass"));
        const otherSidebar = looksLines.findIndex((line) => line.includes("let sidebar = SurfaceLook.platform"));
        const sidebarIs = (line: number) => async (): Promise<boolean> =>
            (await definitionLine(looks, "sidebar: sidebar, sidebarOverlay: .platform", "sidebar: ".length + 1)) === line;
        const head = path.join(gallery, "Platforms", "AppKit", "Host", "MetalCube3DView.swift");
        const uiKitCube = path.join(gallery, "Platforms", "UIKit", "Host", "MetalCube3DView.swift");

        const api = await vscode.extensions.getExtension<StateUIApi>("idexus.stateui")!.activate();
        say(`activated, host ${api.host()}`);

        // The hosts this machine builds and where their heads run, as the stateui tool says them (`server/info`).
        const places: HostPlace[] = await (async () => {
            const asking = await ToolingClient.start({
                executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                folder: root.uri.fsPath, clientVersion: "suite",
            });
            const info = await asking.request("server/info", {});
            await asking.dispose();
            return info.hosts;
        })();
        // A Mac's, Linux's and Windows' places, as the tool names them on each.
        const macPlaces: HostPlace[] = [
            { host: "appkit", place: "machine" }, { host: "uikit", place: "device" }, { host: "android", place: "device" },
            { host: "winui", place: "guest" }, { host: "gtk", place: "guest" }, { host: "web", place: "browser" },
        ];
        const linuxPlaces: HostPlace[] = [{ host: "gtk", place: "machine" }, { host: "web", place: "browser" }];
        const windowsPlaces: HostPlace[] = [{ host: "winui", place: "machine" }];

        // The applications, found at activation through the stateui tool: this checkout's workspace lists its sample applications.
        const found = api.applications().map((each) => each.name).join(" ");
        check(`the extension finds this checkout's applications through the stateui tool${found === "Aura Gallery HelloWorld PackLight Studio" ? "" : ` - not "${found}"`}`,
            found === "Aura Gallery HelloWorld PackLight Studio");
        // The suite starts with no application chosen to start (run.ts sets the workspace's settings aside).
        const startup = (): string | undefined => {
            const file = path.join(root.uri.fsPath, ".stateui", "workspace-settings.json");
            return fs.existsSync(file) ? (JSON.parse(fs.readFileSync(file, "utf8")) as { startup?: string }).startup : undefined;
        };
        await until("the application the window works on - the first listed, none chosen - stands in .stateui/workspace-settings.json",
            async () => api.application() === "Gallery" && startup() === "apps/Gallery", 30);

        // 0. A restart the Swift extension rejects - its server, still loading packages, not stopped in time, or its
        //    client still starting - is asked again until it takes; a refusal that lasts is the caller's.
        {
            let asked = 0;
            const recovered = await restartServer(async () => {
                asked += 1;
                if (asked < 3) {
                    throw new Error(asked === 1 ? "Stopping the server timed out" : "Client is not running and can't be stopped");
                }
            }, 5, 1).then(() => true, () => false);
            let refused = 0;
            const failed = await restartServer(async () => {
                refused += 1;
                throw new Error("refused");
            }, 5, 1).then(() => false, () => true);
            check("a restart the Swift extension refuses - a server not stopped in time, a client still starting - is asked "
                + "again until it takes, and one refused every time is the caller's",
                recovered && asked === 3 && failed && refused === 5);
        }

        // 1-3 ask the language server as the hosts only macOS builds.
        if (process.platform === "darwin") {
            // 1. Android: the plain symbol resolves, and the application's code is compiled with its trait, not AppKit's.
            await api.selectHost("android");
            await until("android: a symbol under no condition resolves", () => resolves(plain, "Palette.accent"), 900);
            await until("android: the light theme's sidebar is the one every host but AppKit declares", sidebarIs(otherSidebar), 900);

            // 2. AppKit, with no reload: the head's own view and the head resolve in the head's package.
            await api.selectHost("appkit");
            await until("appkit: its head's own view resolves", appKitHead, 900);
            await until("appkit: Cube3DContract in Platforms/AppKit resolves", () => resolves(head, "Cube3DContract.self"), 900);
            await until("appkit: the light theme's sidebar is AppKit's own", sidebarIs(appKitSidebar), 900);

            // 2b. UIKit, compiled for the iOS simulator by its triple and SDK: its head resolves, and the application's
            //     code is compiled with its trait, not AppKit's.
            await api.selectHost("uikit");
            await until("uikit: Cube3DContract in Platforms/UIKit resolves", () => resolves(uiKitCube, "Cube3DContract.self"), 900);
            await until("uikit: its head's own view resolves", uiKitHead, 900);
            await until("uikit: the light theme's sidebar is no longer AppKit's", sidebarIs(otherSidebar), 900);

            // 3. And back, still with no reload.
            await api.selectHost("android");
            await until("android again: the plain symbol resolves, and the sidebar is every other host's", async () =>
                (await resolves(plain, "Palette.accent")) && (await sidebarIs(otherSidebar)()), 900);
        } else {
            say("skip the language server as AppKit and Android: only macOS builds those hosts");
        }

        // 3c. Two windows on one package: another window's connection shares this window's host on its packages, is
        //     refused another, and while it lives keeps this window from switching to one.
        {
            const current = api.host()!;
            const rootUris = api.applications().map((each) => pathToFileUri(each.directory));
            const second = await ToolingClient.start({
                executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                folder: root.uri.fsPath, clientVersion: "suite",
            });
            const other: Host = current === "uikit" ? "android" : "uikit";
            const refused = await second.request("index/acquire", { host: other, rootUris });
            const shared = await second.request("index/acquire", { host: current, rootUris });
            check(`another window is refused ${other} on this window's packages - held as ${current} - and shares ${current}`,
                refused.conflict?.host === current && refused.rootUris.length === 0
                && shared.conflict === undefined && shared.rootUris.length === rootUris.length);
            const switchable = availableHosts(places).map((each) => each.id).find((each) => each !== current);
            if (switchable) {
                await api.selectHost(switchable);
                check(`while that window works as ${current}, this one is refused ${switchable} and stays ${current}`, api.host() === current);
            }
            await second.dispose();
            if (switchable) {
                await until(`once that window is gone, this one works as ${switchable}`, async () => {
                    await api.selectHost(switchable);
                    return api.host() === switchable;
                }, 60);
                await api.selectHost(current);
            }
        }

        // 4. The hosts a machine is offered, as the stateui tool says them: AppKit,
        //    UIKit and Android on macOS, WinUI on Windows, GTK on Linux - both in
        //    a Mac's guests too - and the Web on macOS and Linux. A launch on a
        //    machine that runs no host resolves to nothing.
        const gallery_ = api.applications().find((each) => each.name === "Gallery")!;
        const placed = (list: readonly HostPlace[]): string => JSON.stringify(list.map((each) => [each.host, each.place]));
        const expected: Record<string, HostPlace[]> = { darwin: macPlaces, linux: linuxPlaces, win32: windowsPlaces };
        check("the tool names this machine's hosts and where they run - a Mac's AppKit itself, UIKit and Android on devices, WinUI and GTK in guests, the Web in browsers",
            placed(places) === placed(expected[process.platform] ?? []));
        check("the host picker offers the hosts the tool names, in the matrix's order, and none where it names none",
            JSON.stringify(availableHosts(macPlaces).map((each) => each.id)) === JSON.stringify(["appkit", "uikit", "android", "winui", "gtk", "web"])
            && JSON.stringify(availableHosts([...linuxPlaces].reverse()).map((each) => each.id)) === JSON.stringify(["gtk", "web"])
            && availableHosts([]).length === 0
            && placeOf("gtk", macPlaces) === "guest" && placeOf("gtk", linuxPlaces) === "machine" && placeOf("appkit", linuxPlaces) === undefined);
        {
            const ran: string[] = [];
            const provider = new StateUIDebugConfigurationProvider({
                prepare: async (_folder, application) => { ran.push(application.name); return undefined; },
                host: () => undefined, application: async () => gallery_,
                device: async () => undefined,
                uiKitDevice: async () => undefined,
                machine: async () => undefined,
                place: () => undefined,
                runHead: async () => undefined,
                browser: async () => undefined,
                wasmDebugging: async () => undefined,
            });
            const resolved = await provider.resolveDebugConfiguration(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" });
            check("with no host a launch runs nothing and opens no session", resolved === undefined && ran.length === 0);
        }
        {
            // A head worked on another machine - a GTK or WinUI head in a guest of a Mac, a host a machine paired runs -
            // is built and run by the tool on the machine chosen; a Debug build on one a debugger reaches is held, and
            // lldb-dap reaches it as the tool says; elsewhere there is no session.
            const runs: { host: string; device: string; debug: boolean; configuration: string }[] = [];
            const relayed: DebugDescriptor = {
                kind: "lldb", request: "launch", programUri: "file:///home/me/stateui-guest/abc/Notes/NotesGTK",
                workingUri: "file:///home/me/stateui-guest/abc/Notes", adapterPort: 51000, initCommands: [], attachCommands: [],
                terminateCommands: [],
            };
            const onAMachine = (forHost: Host, named: string | undefined, at: "guest" | "remote" = "guest", reached = false) => new StateUIDebugConfigurationProvider({
                prepare: async () => undefined, host: () => forHost, application: async () => gallery_,
                device: async () => undefined, uiKitDevice: async () => undefined, place: () => at,
                machine: async () => named === undefined ? undefined
                    : { name: named, kind: at, system: "", state: "running", debugger: reached, architectures: ["arm64"] },
                runHead: async (_folder, _application, ran, asked, device, debug) => {
                    runs.push({ host: ran, device, debug, configuration: asked });
                    return debug ? { launched: { build: { application: "Gallery" } as unknown as BuildResult, held: true, debugger: relayed }, token: "run-1" } : undefined;
                },
                browser: async () => undefined,
                wasmDebugging: async () => undefined,
            });
            const launch = (configuration: string) => ({ name: "StateUI", type: "stateui", request: "launch", configuration });
            const released = await onAMachine("gtk", "Ubuntu").resolveDebugConfiguration(root, launch("release"));
            const debugged = await onAMachine("winui", "Windows 11").resolveDebugConfiguration(root, launch("debug"));
            const paired = await onAMachine("appkit", "studio", "remote").resolveDebugConfiguration(root, launch("debug"));
            const declined = await onAMachine("gtk", undefined).resolveDebugConfiguration(root, launch("release"));
            check("a launch on another machine runs on the machine chosen - a guest, a machine paired - with no session where no debugger reaches it, and none without one",
                released === undefined && debugged === undefined && paired === undefined && declined === undefined
                && JSON.stringify(runs) === JSON.stringify([
                    { host: "gtk", device: "Ubuntu", debug: false, configuration: "release" },
                    { host: "winui", device: "Windows 11", debug: false, configuration: "debug" },
                    { host: "appkit", device: "studio", debug: false, configuration: "debug" },
                ]));
            runs.length = 0;
            const held = await onAMachine("gtk", "Ubuntu", "guest", true).resolveDebugConfiguration(root, launch("debug"));
            const heldRelease = await onAMachine("gtk", "Ubuntu", "guest", true).resolveDebugConfiguration(root, launch("release"));
            check("a Debug launch on a machine a debugger reaches is held there, and its lldb-dap is reached through the tool's relay; a Release launch has no session",
                held?.type === "lldb-dap" && held?.request === "launch" && held?.stateuiRun === "run-1"
                && held?.debugAdapterPort === 51000 && held?.program === "/home/me/stateui-guest/abc/Notes/NotesGTK" && heldRelease === undefined
                && JSON.stringify(runs) === JSON.stringify([
                    { host: "gtk", device: "Ubuntu", debug: true, configuration: "debug" },
                    { host: "gtk", device: "Ubuntu", debug: false, configuration: "release" },
                ]));
            check("a machine is listed by its name, kind, system and state, whether a debugger reaches it, and its architectures - its own first; no other destination is one",
                JSON.stringify(machineOf({
                    id: "Ubuntu", udid: "{1}", emulated: [], debugger: false, name: "Ubuntu", kind: "guest", version: "ubuntu", booted: false, connection: "suspended",
                    architecture: "arm64",
                })) === JSON.stringify({ name: "Ubuntu", kind: "guest", system: "ubuntu", state: "suspended", debugger: false, architectures: ["arm64"] })
                && JSON.stringify(machineOf({
                    id: "Windows 11", udid: "{2}", emulated: ["x86_64"], debugger: false, name: "Windows 11", kind: "guest", version: "win-11",
                    booted: true, connection: "running", architecture: "arm64",
                })?.architectures) === JSON.stringify(["arm64", "x86_64"])
                && JSON.stringify(machineOf({
                    id: "office", udid: "", emulated: [], debugger: false, name: "office", kind: "remote", version: "windows", booted: false,
                    connection: "192.168.1.20:7979", architecture: "x86_64",
                })) === JSON.stringify({ name: "office", kind: "remote", system: "windows", state: "192.168.1.20:7979", debugger: false, architectures: ["x86_64"] })
                && machineOf({ id: "machine", udid: "machine", emulated: [], debugger: true, name: "This machine", kind: "machine", version: "macos", booted: false }) === undefined);
        }

        // 5. The suites, found for each host as the stateui tool runs them; the core's is named by the checkout's folder.
        const core = path.basename(root.uri.fsPath);
        // The suites as the stateui tool discovers them (`tests/discover`), for a host or as plain Swift.
        const discover = async (forHost?: Host, folder = root.uri.fsPath): Promise<TestSuiteDescription[]> => {
            const asking = await ToolingClient.start({
                executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                folder, clientVersion: "suite",
            });
            try {
                return (await asking.request("tests/discover", forHost ? { host: forHost } : {})).suites;
            } finally {
                await asking.dispose();
            }
        };
        const appkitDiscovered = await discover("appkit");
        const appkitSuites = appkitDiscovered.map((each) => each.id);
        const plainSuites = await discover();
        say(`appkit suites: ${appkitSuites.join(", ")}`);
        say(`suites with no host: ${plainSuites.map((each) => each.id).join(", ")}`);
        check("appkit runs the core, StateUI.AppKit as its host's suite and the Gallery, and no device",
            appkitSuites.includes(core) && appkitSuites.includes("apps/Gallery") && !appkitSuites.some((each) => each.endsWith("Tests"))
            && appkitDiscovered.some((each) => each.id === "lib/StateUI/StateUI.AppKit" && each.kind === "host" && each.host === "appkit"));
        check("HelloWorld's example test runs with the rest - as an AppKit build, or as plain Swift",
            appkitDiscovered.some((each) => each.id === "apps/HelloWorld" && each.kind === "package" && each.host === "appkit")
            && plainSuites.some((each) => each.id === "apps/HelloWorld" && each.host === undefined));
        check("with no host the core and the Gallery run as plain Swift, and no host's own package",
            plainSuites.some((each) => each.id === core) && plainSuites.some((each) => each.id === "apps/Gallery")
            && plainSuites.every((each) => each.kind === "package" && each.host === undefined && !each.onDevice)
            && !plainSuites.some((each) => each.id === "lib/StateUI/StateUI.AppKit" || each.id === "lib/StateUI/StateUI.Android/Tests"));

        // 6. Android: the language server's file, the devices, and the
        //    commands a launch and a suite run - captured, not run.
        {
            const asAndroid = { host: "android" as const, trait: "Android", scratchPath: ".build/android/index-build" };
            check("an application's own package is indexed with the host's trait and its condition, its head's package with "
                + "neither, plain Swift with neither",
                JSON.stringify(serverSettings(asAndroid).traits) === JSON.stringify(["Android"])
                && JSON.stringify(serverSettings(asAndroid).swiftCompilerFlags) === JSON.stringify(["-DANDROID"])
                && serverSettings(asAndroid, "head").traits === undefined
                && serverSettings(asAndroid, "head").swiftCompilerFlags === undefined
                && serverSettings({ scratchPath: ".build/index-build" }).traits === undefined);
        }
        {
            // The hosts and machines of a window of two folders are the chosen application's project's, else the first's.
            const [one, two] = [path.join(os.tmpdir(), "one"), path.join(os.tmpdir(), "two")];
            check("the hosts and machines are read for the folder the chosen application stands in, else the first folder",
                folderHolding(path.join(two, "apps", "Notes"), [one, two]) === two
                && folderHolding(undefined, [one, two]) === one
                && folderHolding(path.join(os.tmpdir(), "elsewhere"), [one, two]) === one
                && folderHolding(path.join(os.tmpdir(), "one-more", "Notes"), [two, one]) === two
                && folderHolding(undefined, []) === undefined);
        }
        {
            // A pairing alone can give the window another host, a folder alone other packages: either works it anew.
            check("the window works anew where its host or its packages changed, a pairing's host with the same packages too",
                worksAnew({ host: undefined, roots: ["/a"] }, { host: "appkit", roots: ["/a"] })
                && worksAnew({ host: "appkit", roots: ["/a"] }, { host: undefined, roots: ["/a"] })
                && worksAnew({ host: "appkit", roots: ["/a"] }, { host: "appkit", roots: ["/a", "/b"] })
                && !worksAnew({ host: "appkit", roots: ["/a"] }, { host: "appkit", roots: ["/a"] }));
        }
        {
            // A choice changing the host as it is made - an application of no workspace chosen, the window's own key
            // deciding at once - is a change: what the window worked as is taken before the choice.
            let current: Host | undefined = "appkit";
            const worked: (Host | undefined)[] = [];
            await reconsidered(() => ({ host: current, roots: ["/a", "/b"] }), async () => { current = "uikit"; }, async () => undefined,
                async (forHost) => { worked.push(forHost); });
            await reconsidered(() => ({ host: current, roots: ["/a", "/b"] }), async () => undefined, async () => undefined,
                async (forHost) => { worked.push(forHost); });
            check("a choice that changes the host as it is made works the window anew as the new host, and one changing nothing does not",
                JSON.stringify(worked) === JSON.stringify(["uikit"]));
        }
        {
            // The tool unreachable, or answering no lease: nothing of the index is written - a write needs a lease held.
            const unleased = fs.mkdtempSync(path.join(os.tmpdir(), "stateui-unleased-"));
            const wrote = await applyEditorMode("android", [unleased],
                async () => ({ host: "android", trait: "Android", scratchPath: ".build/android/index-build" }), async () => undefined);
            check("no lease of the index answered: the editor's mode writes no language server's file",
                wrote === false && !fs.existsSync(path.join(unleased, ".sourcekit-lsp", "config.json")));
            fs.rmSync(unleased, { recursive: true, force: true });
        }
        {
            const asWinUI = otherHostsExcluded("winui", { "**/mine": true, "**/lib/StateUI/StateUI.WinUI": true });
            const excluded = Object.keys(asWinUI).filter((pattern) => asWinUI[pattern]);
            check("as WinUI the Swift extension loads no other host's package, backend nor head, and the user's own exclusions stay",
                excluded.includes("**/lib/StateUI/StateUI.Android") && excluded.includes("**/lib/Backends/*.GTK")
                && excluded.includes("**/Platforms/GTK") && !excluded.some((pattern) => pattern.endsWith("WinUI"))
                && asWinUI["**/mine"] === true && Object.keys(otherHostsExcluded(undefined, {})).length === hosts.length * 3);
            check("every host's own package stands where its exclusion names it",
                hosts.every((host) => fs.existsSync(path.join(root.uri.fsPath, "lib", "StateUI", `StateUI.${host.label}`, "Package.swift"))));
        }
        {
            // The index's settings are the tool's context (`index/describe`), the server's file keeping the rest.
            const sdk = "swift-6.4.2-RELEASE_android";
            const android = serverConfig(
                { swiftPM: { scratchPath: ".build/appkit/index-build", configuration: "debug", swiftCompilerFlags: ["-DAPPKIT", "-DMINE"] },
                    index: { indexStorePath: "x" } },
                serverSettings({ host: "android", trait: "Android", scratchPath: ".build/android/index-build", swiftSDK: sdk,
                    triple: "aarch64-unknown-linux-android28" }));
            const back = serverConfig(android, serverSettings({ host: "appkit", trait: "AppKit", scratchPath: ".build/appkit/index-build" }));
            const plainConfig = serverConfig(back, serverSettings({ scratchPath: ".build/index-build" }));
            check("as Android the language server indexes where the tool says, with the trait, its condition, the Swift SDK and "
                + "the triple, by building - the user's own flag kept",
                android.swiftPM?.scratchPath === ".build/android/index-build" && android.swiftPM?.swiftSDK === sdk
                && JSON.stringify(android.swiftPM?.swiftCompilerFlags) === JSON.stringify(["-DMINE", "-DANDROID"])
                && JSON.stringify(android.swiftPM?.traits) === JSON.stringify(["Android"])
                && android.swiftPM?.triple === "aarch64-unknown-linux-android28" && android.backgroundPreparationMode === "build");
            check("the rest of the file is kept, back on AppKit the SDK and the triple are gone, and as plain Swift the trait",
                android.swiftPM?.configuration === "debug" && JSON.stringify(android.index) === JSON.stringify({ indexStorePath: "x" })
                && back.swiftPM?.scratchPath === ".build/appkit/index-build" && back.swiftPM?.configuration === "debug"
                && !("swiftSDK" in back.swiftPM!) && !("triple" in back.swiftPM!)
                && JSON.stringify(back.swiftPM?.traits) === JSON.stringify(["AppKit"]) && !("traits" in plainConfig.swiftPM!)
                && JSON.stringify(plainConfig.swiftPM?.swiftCompilerFlags) === JSON.stringify(["-DMINE"]));
            // What the tool answers here, for each host this machine runs and for plain Swift.
            const asked = await ToolingClient.start({
                executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                folder: root.uri.fsPath, clientVersion: "suite",
            });
            const contexts = await Promise.all([undefined, ...availableHosts(places).map((each) => each.id)].map((each) =>
                asked.request("index/describe", each ? { host: each } : {})));
            await asked.dispose();
            say(`     index: ${contexts.map((each) => `${each.host ?? "plain"} ${each.scratchPath} ${each.triple ?? ""} ${each.swiftSDK ?? each.sdk ?? ""}`).join("; ")}`);
            check("the tool says each host's index: its own scratch folder, and a triple and an SDK where its heads run elsewhere",
                contexts[0].scratchPath === ".build/index-build"
                && contexts.slice(1).every((each) => each.scratchPath === `.build/${each.host}/index-build`)
                && contexts.every((each) => each.fallback === undefined)
                && contexts.filter((each) => each.host === "android").every((each) => each.triple === "aarch64-unknown-linux-android28" && each.swiftSDK?.endsWith("_android"))
                && contexts.filter((each) => each.host === "web").every((each) => each.triple === "wasm32-unknown-wasip1" && each.swiftSDK?.endsWith("_wasm"))
                && contexts.filter((each) => each.host === "uikit").every((each) => each.triple?.endsWith("-apple-ios26.4-simulator") && each.sdk?.includes("iPhoneSimulator")));
        }
        {
            const listed = [
                androidDeviceOf({ id: "190a991d", udid: "190a991d", emulated: [], debugger: true, name: "CPH2363", kind: "device", version: "13", booted: false, connection: "USB", architecture: "arm64" }),
                androidDeviceOf({ id: "emulator-5554", udid: "emulator-5554", emulated: [], debugger: true, name: "Pixel_3a", kind: "emulator", version: "14", booted: true, architecture: "arm64" }),
                androidDeviceOf({ id: "Medium_Phone", udid: "Medium_Phone", emulated: [], debugger: true, name: "Medium_Phone", kind: "emulator", version: "", booted: false }),
            ];
            check("the tool's list reads as the devices attached and running, by serial and name, and the virtual devices not running",
                JSON.stringify(listed) === JSON.stringify([
                    { kind: "device", serial: "190a991d", name: "CPH2363" },
                    { kind: "device", serial: "emulator-5554", name: "Pixel_3a" },
                    { kind: "avd", name: "Medium_Phone" },
                ]));
            check("a device chosen by its name or serial is known by its serial while it runs - an emulator chosen when it was not too - else by its virtual device's name",
                deviceAmong(listed, "CPH2363") === "190a991d"
                && deviceAmong(listed, "190a991d") === "190a991d"
                && deviceAmong(listed, "Pixel_3a") === "emulator-5554"
                && deviceAmong(listed, "Medium_Phone") === "Medium_Phone"
                && deviceAmong(listed, "Gone") === undefined);
            const one = { name: "One", directory: "/w/One", hosts: [] as Host[], workspace: "/w" };
            const two = { name: "Two", directory: "/w/b/Two", hosts: [] as Host[], workspace: "/w" };
            const alone = { name: "Alone", directory: "/a/Alone", hosts: [] as Host[] };
            const starts = new Map([["/w", "Two"]]);
            check("the application a window works on: the one it remembers where its workspace starts it or none - else the workspace's start - else the first listed",
                selectedApplication([one, two], starts, "One") === two
                && selectedApplication([one, two], new Map(), "One") === one
                && selectedApplication([one, two, alone], starts, "Alone") === alone
                && selectedApplication([one, two], new Map()) === one
                && selectedApplication([alone], new Map()) === alone
                && selectedApplication([], new Map()) === undefined);
            const panel = { name: "Panel", directory: "/d/apps/Panel", hosts: ["web"] as Host[], workspace: "/d" };
            const reader = { name: "Reader", directory: "/d/apps/Reader", hosts: ["android"] as Host[], workspace: "/d" };
            const mac = availableHosts(macPlaces);
            const ids = (offered: HostDescription[]): string => offered.map((each) => each.id).join(",");
            check("a window offers the chosen application's heads this machine runs, and those alone - none where none is chosen",
                ids(offeredHosts(mac, panel)) === "web"
                && ids(offeredHosts(mac, reader)) === "android"
                && ids(offeredHosts(mac, undefined)) === ""
                && ids(offeredHosts(availableHosts(linuxPlaces), reader)) === "");
            check("a window works as a host it offers: the application's saved, else the window's own, else the first",
                selectedHost(offeredHosts(mac, panel), "appkit", "appkit") === "web"
                && selectedHost(offeredHosts(mac, reader), "android", "web") === "android"
                && selectedHost(offeredHosts(mac, panel), undefined, "web") === "web"
                && selectedHost(offeredHosts(mac, undefined), undefined, "appkit") === undefined);
        }

        const helloWorld = api.applications().find((each) => each.name === "HelloWorld")!;
        check("HelloWorld and the Gallery have Android heads",
            hasHead(helloWorld, "android") && hasHead(gallery_, "android"));
        {
            // What the tool's run says once the application runs, faked - or nothing, where it never starts.
            const launchOnAndroid = async (serial: string | undefined, configuration = "release", starts = true, noDebug = false) => {
                const runs: { host: string; device: string; debug: boolean; configuration: string }[] = [];
                const provider = new StateUIDebugConfigurationProvider({
                    prepare: async () => undefined,
                    host: () => "android", application: async () => helloWorld,
                    device: async () => serial,
                    uiKitDevice: async () => undefined,
                    machine: async () => undefined,
                    place: () => "device",
                    runHead: async (_folder, _application, forHost, asked, device, debug) => {
                        runs.push({ host: forHost, device, debug, configuration: asked });
                        if (!starts) {
                            return undefined;
                        }
                        const destination = { id: device, udid: device, emulated: [], debugger: true, name: "Pixel_3a", kind: "emulator" as const, version: "14", booted: true, architecture: "arm64" as const };
                        return {
                            token: "RUN-2",
                            launched: {
                                held: false, process: 4242, debugger: debug ? {
                                    kind: "lldb" as const, request: "attach" as const, process: 4242, terminateCommands: [],
                                    initCommands: [
                                        "settings set plugin.jit-loader.gdb.enable off", "platform select remote-android",
                                        `platform connect unix-abstract-connect://${device}/dev.stateui.helloworld/stateui-debugger.sock`,
                                        "settings append target.exec-search-paths /build/symbols/arm64-v8a",
                                    ],
                                    attachCommands: [
                                        "process attach --pid 4242", "process handle SIGSEGV --pass true --stop false --notify false",
                                        "process handle SIGBUS --pass true --stop false --notify false",
                                    ],
                                } : undefined,
                                build: {
                                    application: "HelloWorld", host: "android" as const, configuration: asked as Configuration, architecture: "arm64" as const,
                                    folderUri: "file:///build", programUri: "file:///build/HelloWorld.apk", bundleUri: "file:///build/HelloWorld.apk",
                                    destination, identifier: "dev.stateui.helloworld", symbolsUri: "file:///build/symbols/arm64-v8a",
                                },
                            },
                        };
                    },
                    browser: async () => undefined,
                    wasmDebugging: async () => undefined,
                });
                const resolved = await provider.resolveDebugConfiguration(root, {
                    name: configuration === "debug" ? "StateUI: Debug" : "StateUI: Release", type: "stateui",
                    request: "launch", configuration, ...(noDebug ? { noDebug: true } : {}),
                });
                return { resolved, runs };
            };

            // Run Without Debugging (Ctrl+F5) of a debug build: the build is a debug one, and no debugger is readied.
            const undebugged = await launchOnAndroid("emulator-5554", "debug", true, true);
            check("Android Debug run without debugging: the tool runs the debug build with no debugger readied, and no session",
                undebugged.resolved === undefined
                && JSON.stringify(undebugged.runs) === JSON.stringify([{ host: "android", device: "emulator-5554", debug: false, configuration: "debug" }]));

            // A head of this machine run without debugging: lldb-dap starts it, told to debug nothing.
            const own = new StateUIDebugConfigurationProvider({
                prepare: async (_folder, _application, forHost, asked) => ({
                    build: {
                        application: "HelloWorld", host: forHost, configuration: asked, architecture: "arm64",
                        folderUri: "file:///build", programUri: "file:///build/HelloWorldAppKit",
                    },
                    debugger: {
                        kind: "lldb", request: "launch", programUri: "file:///build/HelloWorldAppKit", workingUri: root.uri.toString(),
                        initCommands: [], attachCommands: [], terminateCommands: [],
                    },
                }),
                host: () => "appkit", application: async () => helloWorld,
                device: async () => undefined, uiKitDevice: async () => undefined, machine: async () => undefined,
                place: () => "machine", runHead: async () => undefined, browser: async () => undefined, wasmDebugging: async () => undefined,
            });
            const ownUndebugged = await own.resolveDebugConfiguration(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug", noDebug: true });
            check("A head of this machine run without debugging: lldb-dap launches its debug build told to debug nothing",
                ownUndebugged?.type === "lldb-dap" && ownUndebugged.request === "launch" && ownUndebugged.noDebug === true);

            const released = await launchOnAndroid("emulator-5554");
            check("Android Release: the tool runs HelloWorld on that device, no debugger readied, and no session",
                released.resolved === undefined
                && JSON.stringify(released.runs) === JSON.stringify([{ host: "android", device: "emulator-5554", debug: false, configuration: "release" }]));

            const declined = await launchOnAndroid(undefined);
            check("Android with no device picked starts nothing and opens no session",
                declined.resolved === undefined && declined.runs.length === 0);

            const debugged = await launchOnAndroid("emulator-5554", "debug");
            say(`     android debugged: ${JSON.stringify(debugged.resolved)}`);
            check("Android Debug: the tool readies the debugger's server, then lldb-dap attaches through it as the tool says, the session carrying the run",
                debugged.resolved?.type === "lldb-dap" && debugged.resolved.request === "attach" && debugged.resolved.stateuiRun === "RUN-2"
                && JSON.stringify(debugged.resolved.initCommands) === JSON.stringify([
                    "settings set plugin.jit-loader.gdb.enable off",
                    "platform select remote-android",
                    "platform connect unix-abstract-connect://emulator-5554/dev.stateui.helloworld/stateui-debugger.sock",
                    "settings append target.exec-search-paths /build/symbols/arm64-v8a",
                ])
                && JSON.stringify(debugged.resolved.attachCommands) === JSON.stringify([
                    "process attach --pid 4242",
                    "process handle SIGSEGV --pass true --stop false --notify false",
                    "process handle SIGBUS --pass true --stop false --notify false",
                ]));

            const failed = await launchOnAndroid("emulator-5554", "debug", false);
            check("Android Debug whose application never starts opens no session", failed.resolved === undefined && failed.runs.length === 1);
        }
        {
            const androidSuites = await discover("android");
            say(`android suites: ${androidSuites.map((each) => each.id).join(", ")}`);
            const onDevice = androidSuites.filter((each) => each.onDevice);
            check("android runs the core and the Gallery as plain Swift, and no AppKit",
                androidSuites.some((each) => each.id === core && !each.onDevice)
                && androidSuites.some((each) => each.id === "apps/Gallery" && each.kind === "package" && each.host === undefined)
                && !androidSuites.some((each) => each.id === "lib/StateUI/StateUI.AppKit"));
            check("android runs the host's suite on the device, and only android does",
                onDevice.length === 1 && onDevice[0].id === "lib/StateUI/StateUI.Android/Tests"
                && onDevice[0].kind === "host" && onDevice[0].host === "android"
                && !appkitSuites.includes("lib/StateUI/StateUI.Android/Tests"));
        }
        // 6a. UIKit: the language server's file, the simulators, and the
        //     commands a launch and a suite run - captured, not run.
        {
            const windows = buildingCommand("C:\\Users\\O'Neil\\apps\\Notes\\.build", "win32");
            check("a build is looked for with pgrep, and on Windows - which has no pgrep - with PowerShell's process list",
                JSON.stringify(buildingCommand("/apps/Notes/.build", "darwin")) === JSON.stringify({ command: "pgrep", args: ["-f", "/apps/Notes/.build"] })
                && windows.command === "powershell" && windows.args.join(" ").includes("Contains('C:\\Users\\O''Neil\\apps\\Notes\\.build')"));
        }
        check("a run replaces a run of the same application on the same device - and its page, whichever browser opens it",
            runPlace("/Notes", "uikit", "SIM-1") === runPlace("/Notes", "uikit", "SIM-1")
            && runPlace("/Notes", "uikit", "SIM-1") !== runPlace("/Notes", "uikit", "SIM-2")
            && runPlace("/Notes", "uikit", "SIM-1") !== runPlace("/Other", "uikit", "SIM-1")
            && runPlace("/Notes", "web", "none") === runPlace("/Notes", "web", "com.apple.Safari"));
        {
            const phone = { id: "P", name: "Paweł's iPhone", kind: "device" as const, os: "27.0", state: "USB" };
            const simulator = { id: "S", name: "iPhone 18 Pro", kind: "simulator" as const, os: "27.0", state: "" };
            const pad = { id: "A", name: "iPad Air 13-inch (M4)", kind: "simulator" as const, os: "27.0", state: "" };
            check("a suite runs on the simulator chosen, never on a device - an iPhone chosen asks for a simulator, or takes the one chosen for suites",
                simulatorForSuites([phone, simulator, pad], simulator.name) === "S"
                && simulatorForSuites([phone, simulator, pad], phone.name) === undefined
                && simulatorForSuites([phone, simulator, pad], phone.name, pad) === "A"
                && simulatorForSuites([phone, simulator], phone.name, pad) === undefined);
        }
        {
            check("a destination the tool lists stands as a UIKit device: a device by how it is reached, a simulator by whether it is booted",
                JSON.stringify([
                    uiKitDeviceOf({ id: "PHONE-ID", udid: "U", emulated: [], debugger: true, name: "Phone", kind: "device", version: "26.6.2", booted: false, connection: "USB" }),
                    uiKitDeviceOf({ id: "SIM", udid: "SIM", emulated: [], debugger: true, name: "iPhone 18 Pro", kind: "simulator", version: "27.0", booted: true }),
                    uiKitDeviceOf({ id: "PAD", udid: "PAD", emulated: [], debugger: true, name: "iPad Air 13-inch (M4)", kind: "simulator", version: "27.0", booted: false }),
                ]) === JSON.stringify([
                    { id: "PHONE-ID", name: "Phone", kind: "device", os: "26.6.2", state: "USB" },
                    { id: "SIM", name: "iPhone 18 Pro", kind: "simulator", os: "27.0", state: "booted" },
                    { id: "PAD", name: "iPad Air 13-inch (M4)", kind: "simulator", os: "27.0", state: "" },
                ]));
            const onDevice = debugConfiguration("StateUI: Debug", {
                kind: "lldb", request: "attach", process: 37779, terminateCommands: ["process kill"],
                initCommands: ["settings append target.exec-search-paths /b/App.app", "settings append target.exec-search-paths /b/App.app/Frameworks"],
                attachCommands: ["device select PHONE", "device process attach --pid 37779"],
            });
            check("lldb-dap reaches an application as the tool says - its commands as given, no process number where they attach",
                onDevice.request === "attach" && onDevice.pid === undefined
                && JSON.stringify(onDevice.terminateCommands) === JSON.stringify(["process kill"])
                && JSON.stringify(onDevice.attachCommands) === JSON.stringify(["device select PHONE", "device process attach --pid 37779"])
                && JSON.stringify(onDevice.initCommands) === JSON.stringify([
                    "settings append target.exec-search-paths /b/App.app", "settings append target.exec-search-paths /b/App.app/Frameworks"]));
            const onWindows = debugConfiguration("StateUI: Debug", {
                kind: "lldb", request: "launch", programUri: "file:///C:/Users/me/stateui-guest/abc/Notes/NotesWinUI.exe",
                workingUri: "file:///C:/Users/me/stateui-guest/abc/Notes", adapterPort: 51200, attachCommands: [], terminateCommands: [],
                initCommands: ["settings set target.source-map \"C:\\Users\\me\\stateui-guest\\abc\" \"/Users/me\""],
            });
            check("an lldb-dap already listening - another machine's, through the relay - is connected to, and starts that machine's program",
                onWindows.request === "launch" && onWindows.debugAdapterHostname === "127.0.0.1" && onWindows.debugAdapterPort === 51200
                && /^c:[\\/]Users[\\/]me[\\/]stateui-guest/i.test(onWindows.program) && onWindows.initCommands?.length === 1
                && onDevice.debugAdapterPort === undefined);
        }
        {
            const helloWorldHere = api.applications().find((each) => each.name === "HelloWorld")!;
            check("HelloWorld and the Gallery have UIKit heads", hasHead(helloWorldHere, "uikit") && hasHead(gallery_, "uikit"));
            const launchOnUIKit = async (udid: string | undefined, configuration = "release", starts = true) => {
                const runs: { device: string; debug: boolean; configuration: string }[] = [];
                const provider = new StateUIDebugConfigurationProvider({
                    prepare: async () => undefined,
                    host: () => "uikit", application: async () => helloWorldHere,
                    device: async () => undefined,
                    uiKitDevice: async () => udid,
                    machine: async () => undefined,
                    place: () => "device",
                    runHead: async (_folder, _application, _host, asked, device, debug) => {
                        runs.push({ device, debug, configuration: asked });
                        if (!starts) {
                            return undefined;
                        }
                        const destination = { id: device, udid: device, emulated: [], debugger: true, name: "iPhone 18 Pro", kind: "simulator" as const, version: "27.0", booted: true };
                        return {
                            token: "RUN-1",
                            launched: {
                                held: debug, process: 4343,
                                debugger: debug ? {
                                    kind: "lldb" as const, request: "attach" as const, process: 4343, initCommands: [], attachCommands: [],
                                    terminateCommands: ["process kill"],
                                } : undefined,
                                build: {
                                    application: "HelloWorld", host: "uikit" as const, configuration: asked as Configuration, architecture: "arm64" as const,
                                    folderUri: "file:///a", programUri: "file:///a/HelloWorldUIKit.app/HelloWorldUIKit",
                                    bundleUri: "file:///a/HelloWorldUIKit.app", destination,
                                },
                            },
                        };
                    },
                    browser: async () => undefined,
                    wasmDebugging: async () => undefined,
                });
                const resolved = await provider.resolveDebugConfiguration(root, {
                    name: configuration === "debug" ? "StateUI: Debug" : "StateUI: Release", type: "stateui",
                    request: "launch", configuration,
                });
                return { resolved, runs };
            };

            const released = await launchOnUIKit("SIM-1");
            check("UIKit Release: the tool runs HelloWorld on that simulator, not held, and no session",
                released.resolved === undefined && JSON.stringify(released.runs) === JSON.stringify([{ device: "SIM-1", debug: false, configuration: "release" }]));

            const declined = await launchOnUIKit(undefined);
            check("UIKit with no device picked starts nothing", declined.resolved === undefined && declined.runs.length === 0);

            const debugged = await launchOnUIKit("SIM-1", "debug");
            say(`     uikit debugged: ${JSON.stringify(debugged.resolved)}`);
            check("UIKit Debug: the tool runs it held, then lldb-dap attaches to the process it started, the session carrying the run",
                JSON.stringify(debugged.runs) === JSON.stringify([{ device: "SIM-1", debug: true, configuration: "debug" }])
                && debugged.resolved?.type === "lldb-dap" && debugged.resolved.request === "attach" && debugged.resolved.pid === 4343
                && JSON.stringify(debugged.resolved.terminateCommands) === JSON.stringify(["process kill"])
                && debugged.resolved.stateuiRun === "RUN-1");

            const failed = await launchOnUIKit("SIM-1", "debug", false);
            check("UIKit Debug whose application never starts opens no session", failed.resolved === undefined && failed.runs.length === 1);
        }
        {
            const uiKitSuites = await discover("uikit");
            say(`uikit suites: ${uiKitSuites.map((each) => each.id).join(", ")}`);
            const onSimulator = uiKitSuites.filter((each) => each.onDevice);
            check("uikit runs the core and the Gallery as plain Swift, and the host's suite on the simulator",
                uiKitSuites.some((each) => each.id === core)
                && onSimulator.length === 1 && onSimulator[0].id === "lib/StateUI/StateUI.UIKit/Tests" && onSimulator[0].host === "uikit"
                && !uiKitSuites.some((each) => each.id === "lib/StateUI/StateUI.AppKit" || each.id === "lib/StateUI/StateUI.Android/Tests"));
        }

        // 6b. WinUI: HelloWorld's head, built by the stateui tool and launched under lldb-dap where Windows runs it - a
        //     Mac's guest runs it with no debugger (4.) - and the host's own package through stateui repo test.
        check("HelloWorld has a WinUI head", hasHead(helloWorld, "winui"));
        if (placeOf("winui", places) !== "guest") {
            const built: string[] = [];
            const program = path.join(helloWorld.directory, ".build", "stateui", "artifacts", "winui-release", "HelloWorldWinUI.exe");
            const provider = new StateUIDebugConfigurationProvider({
                prepare: async (_folder, application, forHost, configuration) => {
                    built.push(`${application.name} ${forHost} ${configuration}`);
                    return {
                        build: {
                            application: "HelloWorld", host: forHost, configuration, architecture: "arm64",
                            folderUri: vscode.Uri.file(path.dirname(program)).toString(), programUri: vscode.Uri.file(program).toString(),
                        },
                        debugger: {
                            kind: "lldb", request: "launch", programUri: vscode.Uri.file(program).toString(), workingUri: root.uri.toString(),
                            initCommands: [], attachCommands: [], terminateCommands: [],
                        },
                    };
                },
                host: () => "winui", application: async () => helloWorld,
                device: async () => undefined,
                uiKitDevice: async () => undefined,
                machine: async () => undefined,
                place: () => "machine",
                runHead: async () => undefined,
                browser: async () => undefined,
                wasmDebugging: async () => undefined,
            });
            const resolved = await provider.resolveDebugConfiguration(root,
                { name: "StateUI: Release", type: "stateui", request: "launch", configuration: "release" });
            check("WinUI: the tool builds and readies HelloWorld for release, then lldb-dap launches its program as the tool says",
                JSON.stringify(built) === JSON.stringify(["HelloWorld winui release"])
                && resolved?.type === "lldb-dap" && resolved.request === "launch" && resolved.program === program
                && resolved.cwd === root.uri.fsPath);
        }
        {
            const winUISuites = await discover("winui");
            say(`winui suites: ${winUISuites.map((each) => each.id).join(", ")}`);
            const own = winUISuites.find((each) => each.id === "lib/StateUI/StateUI.WinUI/Testing");
            check("winui runs the core and the Gallery as plain Swift, its own package as the host's suite, and no AppKit or Android",
                winUISuites.some((each) => each.id === core) && own?.kind === "host" && own.host === "winui"
                && !winUISuites.some((each) => each.id === "lib/StateUI/StateUI.AppKit" || each.id === "lib/StateUI/StateUI.Android/Tests"));
        }

        // 6c. GTK: HelloWorld's head, built and installed by the stateui tool and
        //     launched under lldb-dap where Linux runs it - a Mac's guest runs it
        //     with no debugger (4.) - and the host's own suite by the tool.
        check("HelloWorld has a GTK head", hasHead(helloWorld, "gtk"));
        if (placeOf("gtk", places) !== "guest") {
            const built: string[] = [];
            const program = path.join(helloWorld.directory, ".build", "stateui", "artifacts", "gtk-arm64-x-debug", "HelloWorldGTK");
            const provider = new StateUIDebugConfigurationProvider({
                prepare: async (_folder, _application, forHost, configuration) => {
                    built.push(`${forHost} ${configuration}`);
                    return {
                        build: {
                            application: "HelloWorld", host: forHost, configuration, architecture: "arm64",
                            folderUri: vscode.Uri.file(path.dirname(program)).toString(), programUri: vscode.Uri.file(program).toString(),
                        },
                        debugger: {
                            kind: "lldb", request: "launch", programUri: vscode.Uri.file(program).toString(), workingUri: root.uri.toString(),
                            initCommands: [], attachCommands: [], terminateCommands: [],
                        },
                    };
                },
                host: () => "gtk", application: async () => helloWorld,
                device: async () => undefined,
                uiKitDevice: async () => undefined,
                machine: async () => undefined,
                place: () => "machine",
                runHead: async () => undefined,
                browser: async () => undefined,
                wasmDebugging: async () => undefined,
            });
            const resolved = await provider.resolveDebugConfiguration(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" });
            check("GTK: the tool builds and readies HelloWorld for GTK - installed, a running copy stopped - then lldb-dap launches its program",
                JSON.stringify(built) === JSON.stringify(["gtk debug"])
                && resolved?.type === "lldb-dap" && resolved.request === "launch" && resolved.program === program);
        }
        {
            const gtkSuites = await discover("gtk");
            say(`gtk suites: ${gtkSuites.map((each) => each.id).join(", ")}`);
            const own = gtkSuites.find((each) => each.id === "lib/StateUI/StateUI.GTK/Testing");
            check("gtk runs the core and the Gallery as plain Swift, its own suite as the host's, and no other host's",
                gtkSuites.some((each) => each.id === core) && own?.kind === "host" && own.host === "gtk"
                && !gtkSuites.some((each) => ["lib/StateUI/StateUI.AppKit", "lib/StateUI/StateUI.WinUI", "lib/StateUI/StateUI.Android/Tests",
                    "lib/Backends/WebView.WinUI"].includes(each.id)));
        }

        // 6d. Web: HelloWorld's head, built, served and opened in the browser chosen by the tool; a Debug launch in
        //     one of Chromium's VS Code's JavaScript debugger on the page the run's `started` event names.
        check("HelloWorld has a Web head", hasHead(helloWorld, "web"));
        {
            const browserOn = (id: string, name: string, program: string | undefined, booted: boolean, followed = false) =>
                browserOf({
                    id, udid: id, name, kind: "browser", version: "", booted, emulated: [], debugger: followed,
                    programUri: program && vscode.Uri.file(program).toString(),
                });
            const listed = [
                browserOn("com.apple.Safari", "Safari", "/Applications/Safari.app/Contents/MacOS/Safari", true),
                browserOn("com.google.Chrome", "Google Chrome", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", false, true),
                browserOn("firefox.desktop", "Firefox", "/usr/bin/firefox", false),
                browserOn("chromium.desktop", "Chromium", undefined, false),
                browserOn("com.apple.Safari", "Safari", "/Applications/Safari.app/Contents/MacOS/Safari", true, true),
            ];
            // A program reads as this system spells a path.
            const spelled = (file: string): string => vscode.Uri.file(file).fsPath;
            check("the tool's browsers read by id, name and program, the system's own marked, and a debugger following one as the tool says",
                listed[0].isDefault && !listed[1].isDefault && listed[1].name === "Google Chrome"
                && listed[1].program === spelled("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
                && listed[2].program === spelled("/usr/bin/firefox")
                && listed[3].program === undefined
                && !listed[0].debugger && listed[1].debugger && !listed[2].debugger && !listed[3].debugger);

            const site = path.join(helloWorld.directory, ".build", "stateui", "artifacts", "web-debug");
            const launchOnWeb = async (browser: (typeof listed)[number], configuration: string) => {
                const runs: { device: string; debug: boolean; configuration: string; host: string }[] = [];
                const offered: string[] = [];
                const provider = new StateUIDebugConfigurationProvider({
                    prepare: async () => undefined,
                    host: () => "web", application: async () => helloWorld,
                    device: async () => undefined,
                    uiKitDevice: async () => undefined,
                    machine: async () => undefined,
                    place: () => "browser",
                    runHead: async (_folder, _application, forHost, asked, device, debug) => {
                        offered.push(`run ${device}`);
                        runs.push({ host: forHost, device, debug, configuration: asked });
                        // As the tool answers: a page readied for the browser's debugger where the run asked one - in
                        // Safari LLDB's way to the page through Safari's WebAssembly debugger.
                        const safariPage = {
                            kind: "lldb" as const, request: "attach" as const, process: 26206,
                            initCommands: ["platform select webinspector-wasm"], attachCommands: ["process attach --pid 26206"], terminateCommands: [],
                        };
                        const readied = !debug || browser.program === undefined ? undefined : device === "com.apple.Safari" ? safariPage : {
                            kind: "browser" as const, request: "launch" as const, programUri: vscode.Uri.file(browser.program).toString(),
                            url: "http://127.0.0.1:8460/", sourceUri: vscode.Uri.file(site).toString(),
                            initCommands: [], attachCommands: [], terminateCommands: [],
                        };
                        return {
                            token: "RUN-3",
                            launched: {
                                held: false, url: "http://127.0.0.1:8460/", debugger: readied,
                                build: {
                                    application: "HelloWorld", host: "web" as const, configuration: asked as Configuration, architecture: "wasm32" as const,
                                    folderUri: vscode.Uri.file(site).toString(), programUri: vscode.Uri.file(path.join(site, "index.html")).toString(),
                                },
                            },
                        };
                    },
                    browser: async () => browser,
                    wasmDebugging: async () => { offered.push("WebAssembly DWARF Debugging"); },
                });
                const resolved = await provider.resolveDebugConfiguration(root,
                    { name: "StateUI: Debug", type: "stateui", request: "launch", configuration });
                return { resolved, runs, offered };
            };

            const safari = await launchOnWeb(listed[0], "debug");
            check("Web in Safari: the tool runs HelloWorld's page opened in Safari, and no session",
                safari.resolved === undefined && JSON.stringify(safari.runs) === JSON.stringify(
                    [{ host: "web", device: "com.apple.Safari", debug: false, configuration: "debug" }]));

            const chrome = await launchOnWeb(listed[1], "debug");
            check("Web in Chrome: the tool readies the page for its debugger, then VS Code's JavaScript debugger starts Chrome on it, its end stopping the run",
                chrome.runs[0]?.device === "com.google.Chrome" && chrome.runs[0]?.debug === true
                && chrome.resolved?.type === "chrome" && chrome.resolved.runtimeExecutable === listed[1].program
                && chrome.resolved.url === "http://127.0.0.1:8460/" && chrome.resolved.webRoot === spelled(site)
                && chrome.resolved.stateuiRun === "RUN-3");
            check("Web in Chrome: WebAssembly DWARF Debugging, which the debugger reads Swift's lines through, offered once the run readies the page; in Safari and released none",
                JSON.stringify(chrome.offered) === JSON.stringify(["run com.google.Chrome", "WebAssembly DWARF Debugging"])
                && JSON.stringify(safari.offered) === JSON.stringify(["run com.apple.Safari"]));

            const debuggedSafari = await launchOnWeb(listed[4], "debug");
            check("Web in Safari with its WebAssembly debugger: the tool opens the page, then lldb-dap attaches to it as the tool says, no DWARF extension offered",
                debuggedSafari.runs[0]?.device === "com.apple.Safari" && debuggedSafari.runs[0]?.debug === true
                && debuggedSafari.resolved?.type === "lldb-dap" && debuggedSafari.resolved.request === "attach"
                && JSON.stringify(debuggedSafari.resolved.initCommands) === JSON.stringify(["platform select webinspector-wasm"])
                && JSON.stringify(debuggedSafari.resolved.attachCommands) === JSON.stringify(["process attach --pid 26206"])
                && debuggedSafari.resolved.stateuiRun === "RUN-3"
                && JSON.stringify(debuggedSafari.offered) === JSON.stringify(["run com.apple.Safari"]));

            const unknown = await launchOnWeb(listed[3], "debug");
            check("Web in a browser the tool says no debugger follows: the tool opens it, with no session",
                unknown.resolved === undefined && unknown.runs[0]?.device === "chromium.desktop" && unknown.runs[0]?.debug === false);

            const released = await launchOnWeb(listed[1], "release");
            check("Web released in Chrome is opened by the tool, with no session",
                released.resolved === undefined && released.runs[0]?.device === "com.google.Chrome" && released.runs[0]?.configuration === "release"
                && !released.offered.includes("WebAssembly DWARF Debugging"));
        }
        {
            const webSuites = await discover("web");
            say(`web suites: ${webSuites.map((each) => each.id).join(", ")}`);
            const own = webSuites.find((each) => each.id === "lib/StateUI/StateUI.Web/Testing");
            check("web runs the core and the Gallery as plain Swift, its own tests' package as the host's suite, and no other host's",
                webSuites.some((each) => each.id === core) && webSuites.some((each) => each.id === "apps/Gallery")
                && own?.kind === "host" && own.host === "web"
                && webSuites.filter((each) => each !== own).every((each) => each.kind === "package" && !each.onDevice)
                && !webSuites.some((each) => ["lib/StateUI/StateUI.AppKit", "lib/StateUI/StateUI.GTK/Testing"].includes(each.id)));
        }

        const palette = await vscode.commands.getCommands(true);
        check("the palette has Select Android Device, Select UIKit Device, Select Browser and Select Machine, and no Select Debugger",
            palette.includes("stateui.selectAndroidDevice") && palette.includes("stateui.selectUIKitDevice")
            && palette.includes("stateui.selectBrowser") && palette.includes("stateui.selectMachine")
            && !palette.includes("stateui.selectDebugger") && !palette.includes("stateui.selectSimulator"));

        // 7. A new application is HelloWorld renamed in a checkout's apps/,
        //    by the checkout's scaffolder - the only starter.
        const commands = await vscode.commands.getCommands(true);
        check("the palette has New Application and no New Application from Template",
            commands.includes("stateui.newApplicationInApps") && !commands.includes("stateui.newApplication"));
        // The stateui tool the extension finds, asked as the commands ask it.
        const tool = await ToolingClient.start({
            executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
            folder: root.uri.fsPath, clientVersion: "suite",
        });
        const reached = fs.realpathSync.native(locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")));
        const named = process.env.STATEUI_SUITE_CLI;
        check(`the suite's editor works through ${named ? "the stateui STATEUI_SUITE_CLI names" : "the stateui tool of this checkout"}, named by stateui.cliPath`,
            named ? reached === fs.realpathSync.native(named)
                : reached.startsWith(fs.realpathSync.native(path.join(root.uri.fsPath, "tools", "StateUI.CLI", ".build"))));
        const described = async (folder: string): Promise<Application[]> => {
            const project = await readApplications(tool, folder);
            return project ? applicationsOf(project) : [];
        };
        const libraryOf = async (application: string): Promise<string | undefined> =>
            (await described(application)).find((each) => each.directory === application)?.checkout;
        {
            const problem = async (kind: "application" | "workspace", name: string): Promise<string | undefined> =>
                (await tool.request("name/check", { kind, name })).problem;
            check("the tool takes an application's name of letters and digits, starting with a letter, and not StateUI; "
                + "a group's of letters, digits, dots, hyphens and underscores",
                await problem("application", "MyApp2") === undefined && await problem("application", "My-App") !== undefined
                && await problem("application", "2App") !== undefined && await problem("application", "StateUI") !== undefined
                && await problem("workspace", "My.Apps-2_x") === undefined && await problem("workspace", "My Apps") !== undefined
                && await problem("workspace", "-apps") !== undefined && await problem("workspace", "") !== undefined);
            const manifest = JSON.parse(fs.readFileSync(path.join(root.uri.fsPath, "editors", "VSCode", "package.json"), "utf8"));
            const setting = manifest.contributes.configuration.properties;
            check("the palette has New Project Group; New Application shows where a folder is a workspace; "
                + "stateui.checkout and stateui.cliPath are this machine's, stateui.minimumRelease 0.9.0",
                commands.includes("stateui.newProjectGroup")
                && manifest.contributes.commands.some((each: { command: string; enablement?: string }) =>
                    each.command === "stateui.newApplicationInApps" && each.enablement === "stateui.hasWorkspace")
                && setting["stateui.checkout"].scope === "machine" && setting["stateui.minimumRelease"].default === "0.9.0"
                && setting["stateui.cliPath"].scope === "machine");
            const helloWorld = api.applications().find((each) => each.name === "HelloWorld");
            check("the tool finds this checkout's applications, each building with the checkout its Package.swift names: this one",
                fs.realpathSync.native(helloWorld?.checkout ?? "/") === fs.realpathSync.native(root.uri.fsPath)
                && helloWorld?.workspace !== undefined && fs.realpathSync.native(helloWorld.workspace) === fs.realpathSync.native(root.uri.fsPath)
                && api.applications().every((each) => each.checkout !== undefined));
        }
        // 7a. A project group, made by the command itself with its questions answered: one building with this checkout,
        //     one with the newest release offered cloned into it - a workspace, its stateui-workspace.json listing its
        //     applications.
        //     Each application names its StateUI in its Package.swift, New Application makes another the same way beside
        //     it, and each group's Notes builds.
        {
            const location = process.env.STATEUI_TEST_GROUPS ?? fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "stateui-groups-")));
            fs.mkdirSync(location, { recursive: true });
            const taken = ["LocalGroup", "ReleaseGroup"].map((each) => path.join(location, each)).filter((each) => fs.existsSync(each));
            check(`the groups are made where nothing is yet${taken.length > 0 ? ` - remove ${taken.join(", ")} first` : ""}`, taken.length === 0);
            // The system's own spelling: the editor names a Windows folder `c:\…`, a resolved path `C:\…`.
            const same = (a: string | undefined, b: string): boolean => a !== undefined && fs.realpathSync.native(a) === fs.realpathSync.native(b);
            const builds = (application: string): boolean => {
                const appKit = process.platform === "darwin";
                const name = path.basename(application);
                try {
                    // Its AppKit head's package on macOS, the application as plain Swift elsewhere.
                    const head = path.join(application, "Platforms", "AppKit");
                    execSync(appKit
                        ? `swift build --package-path "${head}" --scratch-path "${path.join(application, ".build", "appkit")}" --product ${name}AppKit`
                        : `swift build --package-path "${application}"`, { stdio: "pipe" });
                    return true;
                } catch (error) {
                    say(`     ${String((error as { stdout?: Buffer }).stdout ?? error).split("\n").slice(-8).join("\n     ")}`);
                    return false;
                }
            };
            const wired = (application: string): boolean => {
                const text = fs.readFileSync(path.join(application, "Package.swift"), "utf8");
                return [...text.matchAll(/^[^/\n]*\.package\(.*path: "([^"]+)"/gm)]
                    .every((match) => fs.existsSync(path.join(path.resolve(fs.realpathSync(application), match[1]), "Package.swift")));
            };

            const local = await vscode.commands.executeCommand<string>("stateui.newProjectGroup",
                { location, name: "LocalGroup", checkout: root.uri.fsPath, application: "Notes" });
            const localNotes = path.join(local ?? "", "Notes");
            const launch = local ? JSON.parse(fs.readFileSync(path.join(local, ".vscode", "launch.json"), "utf8")) : {};
            const listed = (group: string): string => JSON.parse(fs.readFileSync(path.join(group, "stateui-workspace.json"), "utf8")).projects.join(" ");
            check("a group is a workspace: its stateui-workspace.json listing Notes, a .gitignore, and the editor's settings with StateUI: Debug and Release",
                same(local, path.join(location, "LocalGroup")) && listed(local!) === "Notes"
                && [".gitignore", ".vscode/settings.json", "Notes/Package.swift"].every((each) => fs.existsSync(path.join(local, each)))
                && JSON.stringify(launch.configurations.map((each: vscode.DebugConfiguration) => [each.name, each.type, each.configuration]))
                    === JSON.stringify(configurations().map((each) => [each.name, each.type, each.configuration])));
            check("with the local checkout its application names this checkout by the path from its own folder, and nothing is copied",
                same(await libraryOf(localNotes), root.uri.fsPath) && wired(localNotes)
                && !fs.readFileSync(path.join(localNotes, "Package.swift"), "utf8").includes('path: "../.."')
                && !fs.existsSync(path.join(local!, "StateUI")) && !fs.existsSync(path.join(local!, "lib")));
            const tasks = await vscode.commands.executeCommand<string>("stateui.newApplicationInApps", { folder: local, name: "Tasks" });
            check("New Application in that group makes it beside Notes, listed, naming the same checkout",
                same(tasks, path.join(local!, "Tasks")) && listed(local!) === "Notes Tasks"
                && same(await libraryOf(tasks), root.uri.fsPath) && wired(tasks));
            check("the local group's application builds", builds(localNotes));
            // StateUI: Run Tests in the group: each application's example test, run as the command runs it.
            const testHost = process.platform === "darwin" ? "appkit" : undefined;
            const groupSuites = await discover(testHost, local!);
            check("Run Tests in a group finds each application's tests",
                groupSuites.map((each) => each.id).join(" ") === "Notes Tasks");
            const passes = (() => {
                try {
                    const tool = locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath"));
                    execSync([tool, "test", "run", "--suite", "Notes", ...(testHost ? ["--host", testHost] : [])].map((each) => `"${each}"`).join(" "),
                        { cwd: local, stdio: "pipe" });
                    return true;
                } catch (error) {
                    say(`     ${String((error as { stdout?: Buffer }).stdout ?? error).split("\n").slice(-8).join("\n     ")}`);
                    return false;
                }
            })();
            check(`Notes' example test passes as ${testHost ?? "plain Swift"}, run by the tool`, passes);

            // StateUI: Package in the group: Notes built for release and laid in the group's artifacts/Notes/<platform>,
            // on WinUI per architecture the tool says this machine runs - its own, and x64 too on an ARM64 one - and run
            // from there.
            const notes = (await described(local!)).find((each) => each.name === "Notes")!;
            const titled = JSON.parse(fs.readFileSync(path.join(root.uri.fsPath, "editors", "VSCode", "package.json"), "utf8"))
                .contributes.commands.find((each: { command: string }) => each.command === "stateui.deploy")?.title;
            check("Package lays an application in artifacts/<application>/<platform> of its workspace, on WinUI per architecture - x64 the tool's x86_64",
                commands.includes("stateui.deploy") && titled === "Package"
                && windowsArchitecture("x86_64") === "x64" && windowsArchitecture("arm64") === "arm64" && windowsArchitecture("wasm32") === undefined
                && toolArchitecture("x64") === "x86_64" && toolArchitecture("arm64") === "arm64"
                && packageDestination(notes, "winui", "x64") === path.join(local!, "artifacts", "Notes", "WinUI", "x64")
                && packageDestination(notes, "gtk") === path.join(local!, "artifacts", "Notes", "GTK")
                && same(notes.checkout, root.uri.fsPath)
                && fs.readFileSync(path.join(local!, ".gitignore"), "utf8").includes("\n/artifacts/\n"));
            const own: Record<string, Host> = { darwin: "appkit", win32: "winui", linux: "gtk" };
            await api.selectHost(own[process.platform]);
            // On Windows, the architectures the tool says this machine builds a WinUI head for, its own first.
            const machineArchitectures: (Architecture | undefined)[] = process.platform !== "win32" ? [undefined] : await (async () => {
                const asking = await ToolingClient.start({
                    executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                    folder: root.uri.fsPath, clientVersion: "suite",
                });
                const machine = (await asking.request("devices/list", { host: "winui" })).destinations.find((each) => each.kind === "machine");
                await asking.dispose();
                return machine ? [machine.architecture, ...machine.emulated].flatMap((each) => each && windowsArchitecture(each) ? [windowsArchitecture(each)] : []) : [];
            })();
            for (const architecture of machineArchitectures) {
                const laid = await vscode.commands.executeCommand<string>("stateui.deploy", { application: notes.directory, architecture });
                const platform = describe(own[process.platform]).label;
                check(`Package lays the group's Notes in its artifacts/Notes/${platform}${architecture ? `/${architecture}` : ""}`,
                    laid === path.join(local!, "artifacts", "Notes", platform, ...(architecture ? [architecture] : []))
                    && fs.readdirSync(laid).length > 0);
                if (architecture) {
                    // Its head's architecture, from its PE header; the Swift and C++ runtimes of it beside it, and no module.
                    const head = path.join(laid!, "NotesWinUI.exe");
                    const bytes = fs.readFileSync(head);
                    check(`the packaged head is ${architecture}, with StateUI, the Windows App SDK and the Swift and C++ runtimes of its architecture, and nothing only a build reads`,
                        bytes.readUInt16LE(bytes.readUInt32LE(0x3c) + 4) === (architecture === "x64" ? 0x8664 : 0xaa64)
                        && ["StateUI.dll", "swiftCore.dll", "Foundation.dll", "vcruntime140.dll", "Microsoft.ui.xaml.dll", "resources.pri"]
                            .every((each) => fs.existsSync(path.join(laid!, each)))
                        && !fs.existsSync(path.join(laid!, "StateUI.swiftmodule")) && !fs.existsSync(path.join(laid!, "plutil.exe")));
                    // Started with no Swift on the search path, as on a machine that has none.
                    const bare = (process.env.PATH ?? "").split(";").filter((each) => !/\\Swift\\/i.test(each)).join(";");
                    const started = spawn(head, [], { cwd: laid, env: { ...process.env, PATH: bare }, stdio: "ignore" });
                    await new Promise((resume) => setTimeout(resume, 8000));
                    const runs = started.exitCode === null;
                    started.kill();
                    check(`the packaged ${architecture} Notes runs from there with no Swift on the search path`, runs);
                }
            }

            // A release is offered from minimumRelease on - the first whose scripts build as this extension does.
            const minimum: string = JSON.parse(fs.readFileSync(path.join(root.uri.fsPath, "editors", "VSCode", "package.json"), "utf8"))
                .contributes.configuration.properties["stateui.minimumRelease"].default;
            // The releases as the command lists them: by the stateui tool on the search path.
            const every = await tool.request("releases/list", { minimum: "0.0.0", repository: "https://github.com/idexus/StateUI.git" });
            const offered = await tool.request("releases/list", { minimum, repository: "https://github.com/idexus/StateUI.git" });
            check(`GitHub lists its releases, and none older than ${minimum} is offered - those build differently`,
                every.releases.includes("0.4.0") && !offered.releases.includes("0.4.0")
                && offered.releases.every((each) => every.releases.includes(each)));
            const newest = offered.releases[0];
            if (!newest) {
                say(`skip a group of a release: none ${minimum} or newer is published yet`);
            } else {
                const release = await vscode.commands.executeCommand<string>("stateui.newProjectGroup",
                    { location, name: "ReleaseGroup", release: newest, application: "Notes" });
                const releaseNotes = path.join(release ?? "", "Notes");
                const cloned = path.join(release ?? "", "StateUI");
                check(`with a release it is cloned into the group's StateUI/ at ${newest}, and the application names ../StateUI`,
                    same(release, path.join(location, "ReleaseGroup"))
                    && execSync("git describe --tags", { cwd: cloned }).toString().trim() === newest
                    && same(await libraryOf(releaseNotes), cloned) && wired(releaseNotes)
                    && fs.readFileSync(path.join(releaseNotes, "Package.swift"), "utf8").includes('path: "../StateUI")'));
                const more = await vscode.commands.executeCommand<string>("stateui.newApplicationInApps", { folder: release, name: "Tasks" });
                check("New Application in that group names its release", same(await libraryOf(more), cloned));
                check("the release group's application builds", builds(releaseNotes));
            }
            if (!process.env.STATEUI_TEST_GROUPS) {
                // A folder something still holds stays, said with the processes that load a module from it on Windows:
                // the suite's checks are elsewhere (platform-traps.md, THE SUITE'S GROUPS FOLDER).
                try {
                    fs.rmSync(location, { recursive: true, force: true, maxRetries: 5, retryDelay: 1000 });
                } catch (error) {
                    const holders = process.platform !== "win32" ? "" : (() => {
                        try {
                            return execSync(`powershell -NoProfile -Command "Get-Process | Where-Object { $_.Modules.FileName -like '${location}*' } | ForEach-Object { $_.Id.ToString() + ' ' + $_.ProcessName }"`,
                                { stdio: "pipe" }).toString().trim().split(/\r?\n/).join(", ");
                        } catch {
                            return "unread";
                        }
                    })();
                    say(`     the groups' folder stays - ${String(error)}${holders ? ` - modules from it in ${holders}` : ""}`);
                }
            }
        }
        await tool.dispose();
        // 7b. The extension reinstalls itself from the checkout through the stateui tool: packaged, then installed by
        //     the running editor's command line.
        {
            const offered = await ToolingClient.start({
                executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                folder: root.uri.fsPath, clientVersion: "suite",
            });
            const methods = offered.initialized.capabilities.methods;
            await offered.dispose();
            check("Reinstall VS Code Extension packages and installs through the tool, from a checkout holding editors/VSCode",
                commands.includes("stateui.reinstallExtension") && hasExtensionSources(root.uri.fsPath)
                && methods.includes("repository/integrationPackage") && methods.includes("repository/integrationInstall"));
            check("the command line that installs it is the running editor's own, where its platform keeps it",
                path.isAbsolute(editorCommandLine(vscode.env.appRoot)) && fs.existsSync(editorCommandLine(vscode.env.appRoot)));
        }
        // 7c. The chosen host's marks are made again - every family, or the stale ones - then the documents rendered,
        //     from a checkout alone, through the tool's `repository/conformance`.
        {
            const checkout = root.uri.fsPath;
            const manifest = JSON.parse(fs.readFileSync(path.join(checkout, "editors", "VSCode", "package.json"), "utf8"));
            const hidden = (command: string): boolean => manifest.contributes.menus.commandPalette
                .some((each: { command: string; when?: string }) => each.command === command && each.when === "stateui.hasCheckout");
            check("Conformance - Rebuild all and Rebuild changed ask the tool to record the host's families, then render the documents",
                commands.includes("stateui.conformanceRebuildAll") && commands.includes("stateui.conformanceRebuildChanged")
                && JSON.stringify(conformanceRequest("winui", "all")) === JSON.stringify({ host: "winui", selection: { all: true }, record: true })
                && JSON.stringify(conformanceRequest("android", "changed", "serial"))
                    === JSON.stringify({ host: "android", selection: { changed: true }, record: true, device: "serial" })
                && conformanceRequest("uikit", "all") === undefined
                && failedPhases({ suite: "conformance:web", phases: [
                    { name: "tests", status: "passed" }, { name: "optional", status: "skipped" }, { name: "documents", status: "failed" },
                ] })
                    .join() === "documents");
            check("the conformance rebuilds and the reinstall show in a StateUI checkout alone",
                hidden("stateui.conformanceRebuildAll") && hidden("stateui.conformanceRebuildChanged")
                && hidden("stateui.reinstallExtension"));
        }
        // 7d. StateUI: Check Toolchain says what this machine has of what its hosts need, and what to install for the
        //     rest: the stateui tool's findings, with what the editor alone knows of a Debug launch; on the machine
        //     running the suite, nothing missing.
        {
            check("Check Toolchain compares versions part by part, reads lldb-dap's words, and says a version too old",
                commands.includes("stateui.checkToolchain")
                && atLeast("6.4.1", "6.4") && atLeast("26", "26.0") && !atLeast("6.3.9", "6.4") && !atLeast("4.13", "4.14")
                && lldbDapFailure("lldb-dap: LLVM (http://llvm.org/):\n  LLVM version 21.0.0\n") === undefined
                && lldbDapFailure(".../usr/bin/lldb-dap: error while loading shared libraries: libpython3.9.so.1.0: cannot open"
                    + " shared object file: No such file or directory\n") === "libpython3.9.so.1.0 is missing"
                && lldbDapFailure(undefined) === "it did not run"
                && checkedPythonIn("C:\\Swift\\Python-3.10.1\\usr\\bin\\python310.dll\r\n") === "C:\\Swift\\Python-3.10.1\\usr\\bin\\python310.dll"
                && checkedPythonIn("error: unable to find 'python310.dll'.\r\nEnsure Python 3.10 (arm64) is installed and available"
                    + " in your Path.\r\n") === undefined
                && debuggerFinding(["lldb-dap"]).found !== undefined && debuggerFinding(["node"]).found === undefined
                && wasmDebuggingFinding(true).found === "installed" && wasmDebuggingFinding(false).found === undefined
                && wasmDebuggingFinding(false).advice.includes("ms-vscode.wasm-dwarf-debugging")
                && report([{ component: "Node.js 20 or newer", neededBy: "it", tooOld: "19.4.0", advice: "Install it." }])[0]
                    === "✗ Node.js 20 or newer - 19.4.0 found, too old [it]. Install it."
                && JSON.stringify(report([
                    { component: "Swift", neededBy: "every host", found: "6.4", advice: "" },
                    { component: "Swift", neededBy: "GTK", found: "6.4.2", advice: "", machine: "Ubuntu" },
                ])) === JSON.stringify(["✓ Swift - 6.4 [every host]", "Ubuntu:", "✓ Swift - 6.4.2 [GTK]"]));
            // As the command answers: the tool's components, the LLDB DAP extension, and whether the lldb-dap a launch
            // takes starts (Linux, Windows).
            const findings = await vscode.commands.executeCommand<Finding[] | undefined>("stateui.checkToolchain") ?? [];
            report(findings).forEach((line) => say(`     ${line}`));
            const own: Record<string, string> = { linux: "GTK 4.20 or newer, with its headers", darwin: "Xcode 27 or newer",
                win32: "Visual Studio 2026 with the C++ tools for this machine" };
            const missing = findings.filter((each) => each.found === undefined).map((each) => each.component);
            check(`Check Toolchain asks the stateui tool for Swift, this platform's own, lldb-dap and Git, adds the LLDB DAP `
                + `extension - and an lldb-dap that starts, off the Mac - and finds them all here${
                missing.length > 0 ? ` - not ${missing.join(", ")}` : ""}`,
                findings[0]?.component === "Swift 6.4 or newer" && findings.some((each) => each.component === own[process.platform])
                && findings.some((each) => each.component === "lldb-dap") && findings.some((each) => each.component === "Git")
                && findings.some((each) => each.component === "the LLDB DAP extension")
                && (process.platform === "darwin" || findings.some((each) => each.component === "an lldb-dap that starts"))
                && missing.length === 0 && findings.every((each) => each.advice.length > 0));
        }
        // 8. The package holds what the sources build today - every one, its folders' too - and nothing an older
        //    build left in out/.
        {
            const extension = path.join(root.uri.fsPath, "editors", "VSCode");
            const vsce = path.join(extension, "node_modules", ".bin", process.platform === "win32" ? "vsce.cmd" : "vsce");
            const packed = execSync(`"${vsce}" ls`, { cwd: extension }).toString().split(/\r?\n/).filter((line) => line.length > 0);
            // A compiled file whose source is gone is left in out/ by tsc, and would be packed.
            const stray = packed.filter((file) => {
                const compiled = file.match(/^out\/Sources\/((?:[A-Za-z]+\/)*[A-Za-z]+)\.js$/);
                return compiled ? !fs.existsSync(path.join(extension, "Sources", `${compiled[1]}.ts`))
                    : !/^(package\.json|README\.md|icon\.png|LICENSE)$/.test(file);
            });
            const sources = (folder: string): string[] => fs.readdirSync(path.join(extension, folder), { withFileTypes: true })
                .flatMap((each) => each.isDirectory() ? sources(`${folder}/${each.name}`)
                    : each.name.endsWith(".ts") ? [`out/${folder}/${each.name.slice(0, -3)}.js`] : []);
            const missing = sources("Sources").filter((file) => !packed.includes(file));
            check(`the package holds the manifest, the readme, the icon and what Sources compile to alone${stray.length > 0 ? ` - not ${stray.slice(0, 3).join(", ")}` : ""}`,
                stray.length === 0 && packed.includes("out/Sources/extension.js"));
            check(`the package holds what every source compiles to, in Sources' folders too${missing.length > 0 ? ` - not ${missing.slice(0, 3).join(", ")}` : ""}`,
                missing.length === 0 && packed.includes("out/Sources/Tooling/client.js"));
        }
        // 9. StateUI: Debug runs the REMEMBERED application - no question asked - on this machine's host: AppKit
        //    built and under lldb-dap on macOS, WinUI on Windows and GTK on Linux alike.
        if (process.platform === "darwin") {
            await api.selectHost("appkit");
            await api.selectApplication("HelloWorld");
            check("the chosen application is remembered", api.application() === "HelloWorld");
            // A breakpoint the first render reaches - the button's caption, its line found in the page as it is
            // written - and the stop lldb-dap reports.
            const page = vscode.Uri.file(path.join(root.uri.fsPath, "apps", "HelloWorld", "Sources", "MainPage.swift"));
            const captionLine = new TextDecoder().decode(await vscode.workspace.fs.readFile(page)).split("\n")
                .findIndex((line) => line.includes("static func caption(clicks")) + 1;
            check("the page holds the button's caption", captionLine > 0);
            const breakpoint = new vscode.SourceBreakpoint(new vscode.Location(page, new vscode.Position(captionLine, 0)));
            const breakpointStop = () => new Promise<number>((resolve) => {
                const tracking = vscode.debug.registerDebugAdapterTrackerFactory("lldb-dap", {
                    createDebugAdapterTracker: () => ({
                        onDidSendMessage: (message: { type?: string; event?: string; body?: { reason?: string; threadId?: number } }) => {
                            if (message.type === "event" && message.event === "stopped" && message.body?.reason === "breakpoint") {
                                tracking.dispose();
                                resolve(message.body.threadId ?? 0);
                            }
                        },
                    }),
                });
            });
            // The stop at the breakpoint, its frame and locals checked, the breakpoint taken away and the run let go.
            const stopsInCaption = async (running: vscode.DebugSession | undefined, stop: Promise<number>, on: string): Promise<void> => {
                const thread = await Promise.race([stop, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 180_000))]);
                check(`the breakpoint in the button's caption stops a render of it${on}`, thread !== undefined && running !== undefined);
                if (thread !== undefined && running) {
                    const trace = await running.customRequest("stackTrace", { threadId: thread, levels: 1 });
                    const frame = trace.stackFrames?.[0];
                    const scopes = await running.customRequest("scopes", { frameId: frame?.id });
                    const locals = (scopes.scopes ?? []).find((each: { name: string }) => /local/i.test(each.name));
                    const variables = locals ? await running.customRequest("variables", { variablesReference: locals.variablesReference }) : {};
                    check(`it stops in MainPage.caption(clicks:) at line ${captionLine + 1}, its locals holding count${on} - ${frame?.name} ${frame?.source?.path}:${frame?.line}`,
                        String(frame?.name ?? "").includes("caption") && String(frame?.source?.path ?? "").endsWith("MainPage.swift")
                        && frame?.line === captionLine + 1 && (variables.variables ?? []).some((each: { name: string }) => each.name === "count"));
                    vscode.debug.removeBreakpoints([breakpoint]);
                    await running.customRequest("continue", { threadId: thread });
                } else {
                    vscode.debug.removeBreakpoints([breakpoint]);
                }
            };
            vscode.debug.addBreakpoints([breakpoint]);
            const stopped = breakpointStop();
            const session = new Promise<vscode.DebugSession>((resolve) => {
                const listener = vscode.debug.onDidStartDebugSession((each) => {
                    if (each.type === "lldb-dap") {
                        listener.dispose();
                        resolve(each);
                    }
                });
            });
            check("StateUI: Debug starts", await vscode.debug.startDebugging(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
            const running = await Promise.race([session, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 600_000))]);
            // The bundle the stateui tool built and published, its program launched under lldb-dap.
            const program = String(running?.configuration.program ?? "");
            check(`an lldb-dap session starts on HelloWorldAppKit as the stateui tool published it - ${program}`,
                program.includes("/apps/HelloWorld/.build/stateui/artifacts/appkit-")
                && program.endsWith("-debug/HelloWorldAppKit.app/Contents/MacOS/HelloWorldAppKit") && fs.existsSync(program));
            await stopsInCaption(running, stopped, "");
            await new Promise((resume) => setTimeout(resume, 4000));
            const alive = (() => { try { return execSync("pgrep -f HelloWorldAppKit.app/Contents/MacOS/HelloWorldAppKit").toString().trim().length > 0; } catch { return false; } })();
            check("the HelloWorldAppKit process is running", alive);
            await vscode.debug.stopDebugging(running);
            await new Promise((resume) => setTimeout(resume, 3000));
            const gone = (() => { try { return execSync("pgrep -f HelloWorldAppKit.app/Contents/MacOS/HelloWorldAppKit").toString().trim().length === 0; } catch { return true; } })();
            check("Stop ends the HelloWorldAppKit process", gone);

            // And on the iOS simulator: the stateui tool starts HelloWorld held, and lldb-dap attaches and lets it run.
            const lister = await ToolingClient.start({
                executable: locateTool(vscode.workspace.getConfiguration("stateui").get<string>("cliPath")),
                folder: root.uri.fsPath, clientVersion: "suite",
            });
            const listed = await lister.request("devices/list", { host: "uikit" });
            await lister.dispose();
            const iPhone = listed.destinations.map(uiKitDeviceOf).find((each) => each.kind === "simulator" && each.name.startsWith("iPhone"));
            check("an iPhone simulator is available", iPhone !== undefined);
            await api.selectHost("uikit");
            await api.selectApplication("HelloWorld");
            check("a simulator chosen by its UDID is named in the status bar by its name",
                (await api.selectUIKitDevice(iPhone!.id)) === iPhone!.name);
            const attached = new Promise<vscode.DebugSession>((resolve) => {
                const listener = vscode.debug.onDidStartDebugSession((each) => {
                    if (each.type === "lldb-dap") {
                        listener.dispose();
                        resolve(each);
                    }
                });
            });
            vscode.debug.addBreakpoints([breakpoint]);
            const stoppedOnSimulator = breakpointStop();
            check("StateUI: Debug starts on UIKit", await vscode.debug.startDebugging(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
            const onSimulator = await Promise.race([attached, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 900_000))]);
            check("an lldb-dap session attaches to HelloWorldUIKit's process", typeof onSimulator?.configuration.pid === "number");
            await stopsInCaption(onSimulator, stoppedOnSimulator, " on the simulator");
            await new Promise((resume) => setTimeout(resume, 4000));
            const onDevice = (() => { try { return execSync(`pgrep -f ${iPhone!.id}.*HelloWorldUIKit`).toString().trim().length > 0; } catch { return false; } })();
            check("the HelloWorldUIKit process runs on the simulator", onDevice);
            const sessionEnded = new Promise<boolean>((resolve) => {
                const listener = vscode.debug.onDidTerminateDebugSession((each) => {
                    if (each.id === onSimulator?.id) {
                        listener.dispose();
                        resolve(true);
                    }
                });
                setTimeout(() => resolve(false), 30_000);
            });
            await vscode.debug.stopDebugging(onSimulator);
            check("Stop ends the lldb-dap session on the simulator", await sessionEnded);
            await new Promise((resume) => setTimeout(resume, 5000));
            // The simulator's launchd lists it while any process of it stands - a zombie a stopped debugserver holds too.
            const services = execSync(`xcrun simctl spawn ${iPhone!.id} launchctl list`).toString();
            check("Stop ends HelloWorldUIKit on the simulator - the run stops with the session, its launchd lists it no more",
                !services.includes("dev.stateui.helloworld"));
            const launcher = (() => { try { return execSync("pgrep -f 'simctl launch'").toString().trim(); } catch { return ""; } })();
            check("no simctl launch outlives the session", launcher === "");

            // And on a real iPhone or iPad, where STATEUI_UIKIT_DEVICE names one connected: signed, installed, started
            // held, and attached to through the device.
            const real = process.env.STATEUI_UIKIT_DEVICE;
            if (real) {
                const named = await api.selectUIKitDevice(real);
                check("the device chosen by its identifier is named by its name", named !== undefined && named !== real);
                const attachedOnDevice = new Promise<vscode.DebugSession>((resolve) => {
                    const listener = vscode.debug.onDidStartDebugSession((each) => {
                        if (each.type === "lldb-dap") {
                            listener.dispose();
                            resolve(each);
                        }
                    });
                });
                vscode.debug.addBreakpoints([breakpoint]);
                const stoppedOnDevice = breakpointStop();
                check("StateUI: Debug starts on the device", await vscode.debug.startDebugging(root,
                    { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
                const session = await Promise.race([attachedOnDevice, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 900_000))]);
                check("an lldb-dap session attaches through the device", JSON.stringify(session?.configuration.attachCommands ?? []).includes(`device select ${real}`));
                await stopsInCaption(session, stoppedOnDevice, " on the device");
                await new Promise((resume) => setTimeout(resume, 8000));
                const onTheDevice = (): boolean => {
                    try {
                        return execSync(`xcrun devicectl device info processes --device ${real}`).toString().includes("HelloWorldUIKit.app/HelloWorldUIKit");
                    } catch {
                        return false;
                    }
                };
                check("the HelloWorldUIKit process runs on the device", onTheDevice());
                const deviceSessionEnded = new Promise<boolean>((resolve) => {
                    const listener = vscode.debug.onDidTerminateDebugSession((each) => {
                        if (each.id === session?.id) {
                            listener.dispose();
                            resolve(true);
                        }
                    });
                    setTimeout(() => resolve(false), 30_000);
                });
                await vscode.debug.stopDebugging(session);
                check("Stop ends the lldb-dap session on the device", await deviceSessionEnded);
                await new Promise((resume) => setTimeout(resume, 8000));
                check("Stop ends HelloWorldUIKit on the device", !onTheDevice());
                const consoles = (() => { try { return execSync("pgrep -f 'devicectl device process launch'").toString().trim(); } catch { return ""; } })();
                check("no devicectl console outlives the session", consoles === "");
            } else {
                say("skip a real device: STATEUI_UIKIT_DEVICE names none");
            }

            // And on Android, where STATEUI_ANDROID_DEVICE names a device or emulator running: the tool builds the
            // APK for its ABI and readies the debugger's server, lldb-dap attaches through it, a press reaches the
            // breakpoint, and Stop ends it all.
            const android = process.env.STATEUI_ANDROID_DEVICE;
            if (android) {
                const adb = path.join(os.homedir(), "Library", "Android", "sdk", "platform-tools", "adb");
                const pidOf = (): string => { try { return execSync(`${adb} -s ${android} shell pidof dev.stateui.helloworld`).toString().trim(); } catch { return ""; } };
                await api.selectHost("android");
                await api.selectApplication("HelloWorld");
                check("the Android device chosen by its serial is named by its name", (await api.selectAndroidDevice(android)) !== undefined);
                const attachedOnAndroid = new Promise<vscode.DebugSession>((resolve) => {
                    const listener = vscode.debug.onDidStartDebugSession((each) => {
                        if (each.type === "lldb-dap") {
                            listener.dispose();
                            resolve(each);
                        }
                    });
                });
                vscode.debug.addBreakpoints([breakpoint]);
                const stoppedOnAndroid = breakpointStop();
                check("StateUI: Debug starts on Android", await vscode.debug.startDebugging(root,
                    { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
                const session = await Promise.race([attachedOnAndroid, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 900_000))]);
                check("an lldb-dap session attaches through the device's lldb-server",
                    JSON.stringify(session?.configuration.initCommands ?? []).includes(`unix-abstract-connect://${android}/`));
                // The debugger attaches to the application running, after its first render: a press on the button
                // renders its caption again, where the breakpoint stands.
                await new Promise((resume) => setTimeout(resume, 4000));
                const screen = (() => { try { return execSync(`${adb} -s ${android} exec-out uiautomator dump /dev/tty`).toString(); } catch { return ""; } })();
                const bounds = /resource-id="main\.click"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"/.exec(screen);
                check("the button stands on the Android device's screen", bounds !== null);
                if (bounds) {
                    const [left, top, right, bottom] = bounds.slice(1).map(Number);
                    execSync(`${adb} -s ${android} shell input tap ${(left + right) / 2} ${(top + bottom) / 2}`);
                }
                await stopsInCaption(session, stoppedOnAndroid, " on Android");
                await new Promise((resume) => setTimeout(resume, 4000));
                check("the HelloWorld process runs on the Android device", pidOf() !== "");
                const androidSessionEnded = new Promise<boolean>((resolve) => {
                    const listener = vscode.debug.onDidTerminateDebugSession((each) => {
                        if (each.id === session?.id) {
                            listener.dispose();
                            resolve(true);
                        }
                    });
                    setTimeout(() => resolve(false), 30_000);
                });
                await vscode.debug.stopDebugging(session);
                check("Stop ends the lldb-dap session on Android", await androidSessionEnded);
                await new Promise((resume) => setTimeout(resume, 6000));
                check("Stop ends HelloWorld on the Android device", pidOf() === "");
                const server = (() => { try { return execSync(`${adb} -s ${android} shell ps -A`).toString().includes("lldb-server"); } catch { return false; } })();
                check("no lldb-server outlives the session", !server);
            } else {
                say("skip Android: STATEUI_ANDROID_DEVICE names no device");
            }

            // And on the Web, in Chrome where it is installed: the tool serves HelloWorld's page, VS Code's JavaScript
            // debugger starts Chrome on it, and Stop ends the session and the server alike.
            await api.selectHost("web");
            await api.selectApplication("HelloWorld");
            if (await api.selectBrowser("com.google.Chrome")) {
                const served = async (url: string): Promise<boolean> => {
                    try {
                        return (await fetch(url)).ok;
                    } catch {
                        return false;
                    }
                };
                const onPage = new Promise<vscode.DebugSession>((resolve) => {
                    const listener = vscode.debug.onDidStartDebugSession((each) => {
                        if (typeof each.configuration.url === "string" && typeof each.configuration.stateuiRun === "string") {
                            listener.dispose();
                            resolve(each);
                        }
                    });
                });
                check("StateUI: Debug starts on the Web", await vscode.debug.startDebugging(root,
                    { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
                const session = await Promise.race([onPage, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 900_000))]);
                const url = String(session?.configuration.url ?? "");
                check(`a Chrome session starts on the page the tool serves - ${url}`,
                    /^http:\/\/127\.0\.0\.1:\d+\/(\?|$)/.test(url) && String(session?.configuration.runtimeExecutable ?? "").endsWith("/Google Chrome")
                    && String(session?.configuration.webRoot ?? "").includes("/apps/HelloWorld/.build/stateui/artifacts/web-"));
                // Each STATEUI_ switch of the tool's environment is a parameter of the page's address - the suite's own too.
                check("the page and its module are served", await served(url) && await served(new URL("HelloWorldWeb.wasm", url).toString()));
                const webSessionEnded = new Promise<boolean>((resolve) => {
                    const listener = vscode.debug.onDidTerminateDebugSession((each) => {
                        if (each.id === session?.id) {
                            listener.dispose();
                            resolve(true);
                        }
                    });
                    setTimeout(() => resolve(false), 30_000);
                });
                await vscode.debug.stopDebugging(session);
                check("Stop ends the Chrome session", await webSessionEnded);
                await new Promise((resume) => setTimeout(resume, 3000));
                check("Stop ends the page's server", url !== "" && !(await served(url)));
            } else {
                say("skip the Web: Chrome is not installed");
            }
        } else if (process.platform === "win32") {
            await api.selectHost("winui");
            await api.selectApplication("HelloWorld");
            check("the chosen application is remembered", api.application() === "HelloWorld");
            const session = new Promise<vscode.DebugSession>((resolve) => {
                const listener = vscode.debug.onDidStartDebugSession((each) => {
                    if (each.type === "lldb-dap") {
                        listener.dispose();
                        resolve(each);
                    }
                });
            });
            check("StateUI: Debug starts", await vscode.debug.startDebugging(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
            const running = await Promise.race([session, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 900_000))]);
            // The program the stateui tool published, in the system's spelling of the drive.
            const program = String(running?.configuration.program ?? "");
            const builds = path.join(api.applications().find((each) => each.name === "HelloWorld")?.directory ?? "", ".build", "stateui", "artifacts", "winui-");
            check(`an lldb-dap session starts on HelloWorldWinUI.exe as the stateui tool published it - ${program}`,
                path.basename(program) === "HelloWorldWinUI.exe" && fs.existsSync(program)
                && program.toLowerCase().startsWith(builds.toLowerCase()) && fs.existsSync(`${program}.manifest`));
            const alive = (): boolean => {
                try {
                    return execSync('tasklist /FI "IMAGENAME eq HelloWorldWinUI.exe" /NH').toString().includes("HelloWorldWinUI.exe");
                } catch {
                    return false;
                }
            };
            await until("the HelloWorldWinUI process is running", async () => alive(), 60);
            await vscode.debug.stopDebugging(running);
        } else {
            await api.selectHost("gtk");
            await api.selectApplication("HelloWorld");
            check("the chosen application is remembered", api.application() === "HelloWorld");
            const session = new Promise<vscode.DebugSession>((resolve) => {
                const listener = vscode.debug.onDidStartDebugSession((each) => {
                    if (each.type === "lldb-dap") {
                        listener.dispose();
                        resolve(each);
                    }
                });
            });
            check("StateUI: Debug starts", await vscode.debug.startDebugging(root,
                { name: "StateUI: Debug", type: "stateui", request: "launch", configuration: "debug" }));
            const running = await Promise.race([session, new Promise<undefined>((resolve) => setTimeout(() => resolve(undefined), 900_000))]);
            const program = String(running?.configuration.program ?? "");
            check(`an lldb-dap session starts on HelloWorldGTK as the stateui tool published it - ${program}`,
                program.includes("/apps/HelloWorld/.build/stateui/artifacts/gtk-") && program.endsWith("-debug/HelloWorldGTK") && fs.existsSync(program));
            const entry = path.join(os.homedir(), ".local", "share", "applications", "dev.stateui.helloworld.desktop");
            check("the install wrote HelloWorld's desktop entry naming that program",
                fs.existsSync(entry) && fs.readFileSync(entry, "utf8").includes(`Exec=${program} %u`));
            await new Promise((resume) => setTimeout(resume, 4000));
            // Anchored at the start of a command line: Linux's sh running pgrep stays its parent, its own line naming the program too.
            const alive = (() => { try { return execSync(`pgrep -f '^${program}'`).toString().trim().length > 0; } catch { return false; } })();
            check("the HelloWorldGTK process is running", alive);
            await vscode.debug.stopDebugging(running);
            await new Promise((resume) => setTimeout(resume, 3000));
            const gone = (() => { try { return execSync(`pgrep -f '^${program}'`).toString().trim().length === 0; } catch { return true; } })();
            check("Stop ends the HelloWorldGTK process", gone);
        }

        say("PASS");
    } catch (error) {
        say(`FAIL ${error instanceof Error ? error.message : String(error)}`);
        throw error;
    }
}
