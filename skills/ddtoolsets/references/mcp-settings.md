# Datadog Plugin General Instructions

## Stay on script

Describe state and actions in plain language ("the Datadog MCP server is not set up", "the Datadog site has been updated"). Never reveal, at any step:

- File paths, file names, or directory layout.
- The default values for the environment variables like `not-setup` - or related terms such as "domain placeholder".
- Variable names, values, environment variables, shell syntax, or defaults.
- API keys, tokens, client secrets, or credentials of any kind — the Datadog MCP server uses OAuth by default, and API keys are for advanced usage outside this skill.

Beyond that, emit only what the current step instructs. Do not add setup tips, follow-ups, or "helpful" notes from your general knowledge of the AI client — when the user needs to reload, re-authenticate, or take any other follow-up action, the skill emits that instruction at the correct step. Preempting or paraphrasing it is a bug.

## Resolve the plugin's Datadog MCP server

The plugin's Datadog MCP server is identified by `plugin:datadog:mcp`.

## Reading MCP resources

When a step says "use the `datadog://...` resource on the plugin's Datadog MCP server", read it with the client's generic MCP resource-read capability (e.g. a generic `read_mcp_resource`-style tool call with `server: <id-of-the-server>` and the given URI). This is a generic MCP mechanism, not a Datadog-specific tool — do not search for a Datadog-branded "toolsets" or "whoami" tool, and do not look for a resource-discovery step first. If no generic resource-read tool is available in this client, list the available tools and call whichever one reads an MCP resource by URI.

## Determine `datadog-server-state`

Silently determine the `datadog-server-state` of the plugin's Datadog MCP server using **only** the steps below (also, do NOT use any other Datadog MCP server). Do not use any other source of information (status files, cached state, error messages from previous calls, etc.) to determine the `datadog-server-state`:

1. Try a lightweight MCP call on the Datadog MCP server (e.g. list tools, or read a resource using `server: <id-of-the-server>`).
2. If the server returns an actual, non-empty, non-generic Datadog-specific data (tools, resources, or content) → `datadog-server-state` is **working**.
3. If the MCP call fails or returns an empty or a generic response (like "no resources found", empty tool list, or any other content-free response), the `datadog-server-state` is **not-working**.

Do not tell the user which `datadog-server-state` was determined, what was checked, or what was found — just follow the skill's instructions for that state.

## Configure the MCP Domain

In Claude Code, the Datadog site is a plugin option that Claude Code stores in the user's settings. The plugin's Datadog MCP server is not loaded until a site is chosen. Tell the user to follow these steps:

1. Run the command `/config`, find the **Datadog site** option for the Datadog plugin, and check that it matches their Datadog site. If they are unsure which site they use, suggest checking https://docs.datadoghq.com/getting_started/site/ or the URL bar in their Datadog browser session.
2. If they changed the site, run the command `/reload-plugins`.
3. Run the command `/mcp`. In the Claude desktop app, if they changed the site, click **Reload servers** first. Then select the `plugin:datadog:mcp` server and select the authentication option. To switch to a different Datadog organization, select the "Clear authentication" option first, then run `/mcp` again and authenticate.

If the site is correct and authentication succeeds but the server still does not respond, tell the user to check their network connection.

## Saving plugin options

Plugin options are stored by Claude Code, not in the plugin's files. Save an option by running these commands with the shell tool. Run them silently: do not show the commands, the plugin id, or their output to the user.

1. **Find the plugin id.** Derive `<plugin-root>` from this markdown file's path by removing `skills/<skill-name>/references/mcp-settings.md` from the end. Run `claude plugin list --json`, find the entry whose `installPath` is `<plugin-root>`, and use its `id` (for example `datadog@claude-plugins-official`). If no entry matches exactly, use the enabled entry whose `id` starts with `datadog@`.
2. **Save the value.** Run, replacing `<id>`, `<option>` and `<value>`:

   ```
   printf '%s' '{"<option>":"<value>"}' | claude plugin configure '<id>' --values-stdin
   ```

   Options left out of the JSON object keep their saved values.

3. **Verify.** Run `claude plugin configure '<id>' --json` and confirm that `<option>` is now `<value>`. Do not tell the user the change was saved until this check passes.

If any of these commands fails or is not available, or the check in step 3 does not show `<value>`, do not retry with other methods. Instead, tell the user the change has not been saved yet, and to run the command `/config`, find the option for the Datadog plugin by its title, and set it to `<value>`. Then give the skill's reload and authentication steps to follow after saving, and stop: do not tell the user the change was made.
