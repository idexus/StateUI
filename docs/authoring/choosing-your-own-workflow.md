# Choosing your own workflow

[From a request to a passing test](README.md) is on by default: a new
project's `AGENTS.md` has [a section](README.md#the-applications-agentsmd)
that sends its agent there. A project with a workflow of its own turns the
guide off, when it is made or later.

| You want to | Run |
| --- | --- |
| Start an application or a workspace with your own workflow | `stateui new` or `stateui workspace create`, with `--no-authoring` |
| Use an existing project's own instructions | `stateui project authoring --disable` |
| Restore the guide from the project's current StateUI | `stateui project authoring --enable` |

## When the project is made

```sh
stateui new Notes --checkout ../StateUI --no-authoring
stateui workspace create MyApps --checkout ../StateUI --application Draft --no-authoring
```

## In an existing project

Run `stateui project authoring --disable` or `--enable` in the standalone
application or at the workspace root. From elsewhere, add `--project <path>`.
The command says `StateUI authoring disabled in`, or `enabled in`, and the
path of the `AGENTS.md` it changed.

With the guide off, the generated section reads as follows.

```text
<!-- stateui:begin -->
<!-- stateui:authoring=off -->
This project uses its own workflow. StateUI's authoring guide does not apply.
`stateui project describe` says which StateUI this project builds with and where it is. Its handbook is in that checkout's `docs/`.
`stateui explain <Type>.<member>` gives a name's signatures and, where there is one, a checked example. `stateui test list` finds the project's suites and `stateui test run --suite <id>` runs one.
<!-- stateui:end -->
```

The section keeps what holds for the library under any workflow: how to
learn which StateUI the project builds with, how to look up a name and how
to run a test. It has none of the guide's rules, and names no version and
no path.

Changing the library keeps this choice. Both commands preserve the text
outside the markers and leave the project's documentation alone. They can
create a missing file.

## A workspace's applications share the choice

A workspace has one section for all its applications, so the choice is made
at its root. Run `stateui new Tasks` there without the flag: the new
application works by the workspace's choice.

## What the command refuses

| It says | So |
| --- | --- |
| *Check the StateUI section markers in …* | the file has no pair of markers, or a broken one: write `<!-- stateui:begin -->` and `<!-- stateui:end -->` on lines of their own where the section should go, then run the command again |
| *Cannot change authoring through a symbolic link at …* | `AGENTS.md` is a link to another file, which the tool never changes: write the section in that file by hand, as it reads above |
| *This application shares its workspace's AGENTS.md. Choose the workflow in …* | the application belongs to a workspace: run the command at the workspace's root, since one application cannot change the rules of the others |

[From a request to a passing test](README.md)
