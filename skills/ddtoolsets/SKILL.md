---
name: ddtoolsets
description: Manages toolsets for the plugin's Datadog MCP server. Use when the user wants to view, enable, or disable toolsets that control which tools are available on the MCP server.
---

## Datadog MCP Server

The id of the Datadog MCP Server referenced on this document is `plugin:datadog:mcp`. You MUST use this specific server even if there are other Datadog servers.

## Shared reference

**This is a hard gate, not a suggestion.** You MUST actually read [references/mcp-settings.md](references/mcp-settings.md) before proceeding and writing any user-facing text, asking any question, or performing any file edit suggested by this skill — even if you believe you already know its contents from a prior turn or a prior session. Do not answer from memory of Datadog site codes, domains, or file paths; the tables and path rules in that file are the only authoritative source, and they can differ from your general knowledge or from what you've seen in other contexts.

The `references/mcp-settings.md` file contains the `datadog-server-state` check and the other shared rules used by the flows below.

## Entry flow

Check the `datadog-server-state` (see `mcp-settings.md`). Use the `datadog://mcp/toolsets` resource on the plugin's Datadog MCP server as the MCP call (do NOT use any other Datadog MCP server). Do not output anything until the `datadog-server-state` and resource content are available, and proceed based on the results:

- **datadog-server-state=working** AND **valid content** — without any preamble, go to the [Toolsets Flow](#toolsets-flow).
- **datadog-server-state=not-working** OR **not valid content** — without any preamble, tell the user the plugin's Datadog MCP server is not connected, give them the steps in "Configure the MCP Domain" in `mcp-settings.md`, and stop.

When communicating with the user below, describe the server state and actions in plain language. Do not reveal what was checked, what was found, or any implementation details like file contents or variable values.

## Toolsets Flow

A toolset is a named group of related tools for a specific Datadog feature. Enabling a toolset makes its tools available; disabling it removes them.

### Toolset aliases

A toolset alias is a name that stands in for a fixed set of toolsets (its `expandsTo` list) — e.g. a toolset alias might expand to `logs,metrics,traces`. Toolset aliases come from the same `datadog://mcp/toolsets` resource as individual toolsets, each carrying its own `expandsTo` set of toolset names.

The server accepts a toolset alias name anywhere it accepts a toolset name — enabling a toolset alias enables every toolset in its `expandsTo` set, exactly as if they had been listed individually. This works in both directions:

- **Expand** — the user names a toolset alias to enable/disable/replace with; treat it as shorthand for every toolset in its `expandsTo` set.
- **Collapse** — if the resulting explicit list happens to contain every toolset in a toolset alias's `expandsTo` set, write the toolset alias name in place of those toolsets instead of listing them individually.

Toolset aliases are a convenience, not a separate capability — a toolset alias never grants a tool that isn't already covered by the toolsets it expands to.

### How toolset defaults work

The **Datadog MCP toolsets** plugin option (`mcp_toolsets`) controls which toolsets are active. Claude Code stores it in the user's settings, so it survives plugin updates. Until the user changes it, it holds the plugin's default list, `core,visualizations`.

Always save an explicit comma-separated list — never an empty value.

The order of toolsets in the comma-separated list is not meaningful. `core,alerting` and `alerting,core` are equivalent. When comparing lists, compare as sets, not strings.

### 1. Gather toolset information

Use the content of the `datadog://mcp/toolsets` resource from the plugin's Datadog MCP server. This tells you which toolsets exist, which are currently enabled, which are defaults, what each one does, and which toolset aliases are available (each with its `expandsTo` set of toolset names). Present all toolsets **and** toolset aliases that are available to the user — **do not** summarize and **do** choose the best format for the client (selectable list, table, grouped summary, etc.). Make it easy for the user to identify which toolsets are currently enabled and which toolsets and toolset aliases are available to them.

A toolset alias shows as currently enabled when every toolset in its `expandsTo` set is currently enabled.

Also read the saved `mcp_toolsets` plugin option, silently: find the plugin id as described in "Saving plugin options" in `mcp-settings.md`, then run `claude plugin configure '<id>' --json`. The saved value is the user's current selection, and every change below starts from it. If the option is unset, the current selection is `core,visualizations`. If the option cannot be read, tell the user to manage **Datadog MCP toolsets** in `/config`, and stop.

The resource reports the toolsets the running server has enabled, which can differ from the saved selection: a saved change takes effect only once the server reconnects after `/reload-plugins`, and a `DD_MCP_TOOLSETS` environment variable overrides the option. If they differ, show the saved selection as the one being edited, and tell the user it is not active yet: they need to follow the reload and reconnect steps in [5. Confirm](#5-confirm), or an environment variable may be overriding it.

Any toolset name in the current selection that does not appear in the `datadog://mcp/toolsets` resource is unknown — ignore it when presenting to the user and silently drop it when writing the updated list.

### 2. Understand the user's intent

The user may want to:

- **Add** more toolsets to the currently enabled list
- **Remove** toolsets from the currently enabled list
- **Replace** the entire list with a specific set of toolsets

Understand the user's intent from their response. Ask for clarification if ambiguous.

The user may refer to a toolset by its individual name or by a toolset alias name. Treat a toolset alias reference as shorthand for every toolset in its `expandsTo` set.

**Important:** If the current default value is empty (server defaults) and the user wants to add a toolset, you need to know what the defaults ARE so you can build the full list. Use the default information from the `datadog://mcp/toolsets` resource.

### 3. Compute the new toolset list

Apply the user's changes to produce a new comma-separated value for the `mcp_toolsets` plugin option:

- First, expand any toolset alias names found in the current toolset list (from step 1) and any toolset alias the user named (to add, remove, or as part of a replacement list) into their `expandsTo` sets of toolset names, then apply the add/remove/replace against that expanded set.
- If the user wants to revert to defaults (e.g. "reset", "use defaults") → use the plugin's default list, `core,visualizations`.
- If the resulting list contains every item in a toolset alias's `expandsTo` set → replace those items with the toolset alias name. If more than one toolset alias is fully covered, prefer the toolset alias that covers the most toolsets first, then repeat for whatever toolsets remain.
- If all toolsets would be removed → use the plugin's default list, `core,visualizations`, and warn the user that the plugin's default toolsets will be used instead.
- If the resulting explicit list does not include `core` → warn the user before applying. The `core` toolset provides essential Datadog functionality and most workflows depend on it. Only proceed without `core` if the user explicitly confirms.
- Otherwise → use the explicit comma-separated list.

### 4. Apply the change

Save the new list as the `mcp_toolsets` option, following "Saving plugin options" in `mcp-settings.md`. Do not edit the registration file. If saving falls back to `/config`, the option's title is **Datadog MCP toolsets**.

### 5. Confirm

Tell the user the toolsets have been updated including which toolsets are now enabled, and that they need to follow these steps:

1. Run the command `/reload-plugins`
2. Reconnect the Datadog MCP server so it picks up the new toolsets:
   - In the Claude Code CLI: run the command `/mcp` and select the `plugin:datadog:mcp` server
   - In the Claude desktop app: run the command `/mcp` and click **Reload servers**, or start a new session
3. Authenticate or re-authenticate as required
