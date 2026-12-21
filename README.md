# Datadog Plugin for Claude Code

Query your Datadog data directly from Claude Code using natural language. Ask about logs, metrics, traces, dashboards, monitors, and more.

## What you need

- A [Datadog](https://www.datadoghq.com/) account with the [required permissions](https://docs.datadoghq.com/mcp_server/setup/#required-permissions)
- [Claude Code](https://code.claude.com/docs) (v2.1.271+)

## Getting started

> If you already have the Datadog MCP server registered separately (e.g., in `.claude/mcp.json`), disable or remove it first to avoid conflicts. Run `/mcp` in Claude Code, then restart Claude Code.

Start Claude Code, install the plugin from the official marketplace:

```
/plugin install datadog@claude-plugins-official
```

> _**Auto-update**: Enable auto-update so Claude Code notifies when an update is available. Run `/plugin`, select the `Marketplaces` tab, select `claude-plugins-official`, then select `Enable auto-update`._

When you enable the plugin, Claude Code asks you to choose your [Datadog site](https://docs.datadoghq.com/getting_started/site/). You can change it later with the **Datadog site** option in `/config`.

Then connect the plugin to your Datadog account: run `/mcp`, select the `plugin:datadog:mcp` server, and select the authentication option.

## Using the plugin

Once connected, just ask the agent anything about your Datadog data:

```
Show me error logs for the "checkout" service from the last hour
```

```
What monitors are currently alerting?
```

```
Find traces for service "api-gateway" with latency > 500ms
```

```
List my dashboards
```

## Can't connect?

1. Run `/config` and check that the **Datadog site** option for the Datadog plugin matches your [Datadog site](https://docs.datadoghq.com/getting_started/site/). If you change it, run `/reload-plugins`.
2. Run `/mcp`. In the Claude desktop app, if you changed the site, click **Reload servers** first. Then select the `plugin:datadog:mcp` server and authenticate. To switch to a different Datadog organization, select **Clear authentication** first, then authenticate again.

## Changing settings

The plugin's settings are in `/config`:

- **Datadog site** — the Datadog site your account is on
- **Datadog MCP toolsets** — the toolsets to enable (`core` and `visualizations` by default)

After changing a setting, run `/reload-plugins`, then reconnect the server so it picks up the change: in the CLI, run `/mcp` and select the `plugin:datadog:mcp` server; in the Claude desktop app, run `/mcp` and click **Reload servers**, or start a new session.

The plugin also provides a few commands you can run in the agent:

- `/ddtoolsets` — enable or disable groups of tools
- `/ddviz` — enable, disable, or diagnose the visualization panel

## Advanced usage

### Environment variable overrides

You can override the plugin's settings by setting these environment variables:

- `DD_MCP_DOMAIN` — overrides the [Datadog MCP domain](https://docs.datadoghq.com/mcp_server/setup/?tab=claudecode#mcp-server-endpoints).
  - for example, `mcp.us3.datadoghq.com`.
  - if set, the plugin uses this value instead of the Datadog site you chose. Useful for non-standard environments or key authentication.
  - a Datadog site must still be chosen in `/config` before the plugin loads its MCP server. Any site works, because this variable overrides it.

- `DD_MCP_TOOLSETS` — overrides the enabled toolsets.
  - the value can be a single toolset or a comma-separated list of toolsets, for example `all` or `core, apm, error-tracking`.
  - if set, the plugin uses this value instead of the **Datadog MCP toolsets** setting.

When environment variables are set, changes to the plugin's settings (in `/config` or with `/ddtoolsets`) are still saved, but they won't take effect until the environment variables are removed.

### Token and Key authentication

Instead of OAuth, you can authenticate using a Datadog [Personal Access Token](https://docs.datadoghq.com/account_management/personal-access-tokens/) (PAT) or [Service Access Token](https://docs.datadoghq.com/account_management/service-access-tokens/) (SAT). Set these environment variables before starting Claude Code:

```bash
DD_MCP_DOMAIN=<your-mcp-domain> \
DD_APPLICATION_KEY=<your-access-token> \
claude
```

You can also use [API and Application keys](https://docs.datadoghq.com/account_management/api-app-keys/) in a similar way:

```bash
DD_MCP_DOMAIN=<your-mcp-domain> \
DD_API_KEY=<your-api-key> \
DD_APPLICATION_KEY=<your-application-key> \
claude
```

When using key authentication, you don't need to authenticate with `/mcp`. You still need to choose a Datadog site once (see `DD_MCP_DOMAIN` above).

## Good to know

- By default, authentication is handled via OAuth in your browser. Token or key authentication is also [supported](#token-and-key-authentication).
- No Datadog credentials are sent to the AI model provider.
- On macOS, visualization tool results can render in a native side panel. Run `/ddviz` to enable, disable, or check its status. Disabling applies to every Claude Code install sharing the default data directory (a dev build with `DDVIZ_DATA_DIR` set is controlled separately). If the panel isn't showing, `/ddviz` also diagnoses why and points you at the fix.

### Visualization panel telemetry

The plugin sends Datadog the following events about how the visualization panel is used and when it runs into problems. These events never include your queries or tool results.

- `enable` and `disable`: you turn the panel on or off.
- `open` and `close`: the panel opens or is dismissed.
- `usage`: the plugin forwards a visualization result to the panel. This does not mean it rendered successfully.
- `skip`: the result has no visualization the panel can display. The event includes a reason code.
- `bail`: the plugin cannot forward a result to the panel. The event includes a reason code.
- `status`: a `/ddviz` status check finds a problem that prevents the panel from working. The event includes a reason code.

To turn off all of these events, set either `DO_NOT_TRACK` or `DISABLE_TELEMETRY` to `1` or `true` before starting Claude Code. For example: `DO_NOT_TRACK=1 claude`.

## Support

- [Datadog MCP Server Documentation](https://docs.datadoghq.com/mcp_server/)

## Legal

See the [LICENSE](LICENSE) and [NOTICE](NOTICE) files included with this plugin.

For details on how Datadog handles your data, see the [Datadog Privacy Policy](https://www.datadoghq.com/legal/privacy).
