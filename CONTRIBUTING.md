# Contributing to Unframe

Thanks for helping build Unframe. This page covers the workflow and the policy for AI-assisted work. It is deliberately short and will grow with the project.

## Workflow

- Work on a feature branch (`feature/<short-topic>`), never directly on `main`.
- Open a pull request and get a review from the other developer before merging.
- Keep pull requests focused. Describe what changed and how you checked it.
- Do not commit the reference app's APK/XAPK, decompiled code, extracted assets, proprietary templates or shaders, reverse-engineering tools, emulator images, credentials or temporary files. Unframe contains original code and independently designed assets only.

## AI-assisted development

Parts of Unframe are written with [Claude](https://www.anthropic.com/claude), a model made by [Anthropic](https://www.anthropic.com), used through Claude Code. We acknowledge this openly.

**What Claude is used for.** Platform research, architecture and design, implementation, debugging, testing and documentation.

**Rules for AI-assisted changes.**

1. A human developer owns every change they submit, whether or not an AI wrote part of it. Read and understand AI-written code before opening a pull request.
2. AI-assisted pull requests get the same review as any other.
3. Run the checks (analysis, formatting, tests) yourself. Do not rely on an AI's statement that something passes.
4. Never paste secrets, credentials or private data into an AI tool.
5. Do not ask an AI to reproduce proprietary code, assets or templates from another product.

**Commit attribution.** When Claude materially contributed to a commit (wrote or substantially changed code, tests or documentation), end the commit message with this trailer, after a blank line:

```text
Co-Authored-By: Claude <noreply@anthropic.com>
```

GitHub then shows Claude as a co-author. Do not add the trailer to commits Claude did not contribute to, and do not rewrite earlier commits to add or remove it. Human authorship stays in the commit's author field and is never replaced.

## Contributor list

The maintainers keep the list in the [README](README.md#contributors). Do not add names, emails or profiles for people who have not asked to be listed.
