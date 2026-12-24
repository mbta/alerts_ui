# AlertsUI

A UI for creating and modifying alerts

## Setup

### Requirements

- [`asdf`](https://asdf-vm.com/) with plugins: `elixir`, `erlang`, `nodejs`, `protoc`
  - `asdf plugin add elixir https://github.com/asdf-vm/asdf-elixir.git`
  - `asdf plugin add erlang https://github.com/asdf-vm/asdf-erlang.git`
  - `asdf plugin add nodejs https://github.com/asdf-vm/asdf-nodejs.git`
  - `asdf plugin add protoc https://github.com/paxosglobal/asdf-protoc.git`
  - Make sure `asdf` is [configured](https://asdf-vm.com/guide/getting-started.html#_2-configure-asdf) to add shims to your PATH so that you can run i.e. `node` directly
- PostgreSQL 15 (using Homebrew: `brew install postgresql@15`)
  - You will need Postgres client tools in your PATH; if using Homebrew and you
  get an error about missing tools, use `brew link postgresql@15`
  - Make sure the postgres daemon has started: `brew services start postgresql@15`
- [`direnv`](https://direnv.net/) _(optional, for auto-loading env vars)_
- An MBTA v3 API key
  - Visit https://api-dev.mbtace.com for dev or https://api.mbtace.com for prod
  - Register for a developer account and request a key

### Instructions

Install dependencies
1. `asdf install`
2. `mix deps.get`
1. `npm --prefix assets i`

Set up environment variables
1. `cat .envrc.example | sed -e "s/__username__/$(logname)/g" > .envrc`
1. Paste your MBTA API Key to `.envrc` for `API_KEY` and `DEV_API_KEY`
1. `direnv allow`

Create the database and setup the app
1. `mix ecto.setup`
1. `mix ecto.test_setup`


The above assumes you have a PostgreSQL user with the same name as your OS user
(`logname`), which should be the default with a Homebrew install. Otherwise, you
may need to adjust the username in `.envrc`.

If not using `direnv`, you can instead `source .envrc` to perform a one-time
export of the environment variables into your current shell session.

Install playwright browsers:
1. `npx --prefix assets playwright install`

When installing browsers for playwright, you may run into an error `UNABLE_TO_GET_ISSUER_CERT_LOCALLY` if you are using Zscaler. To work around this, on OSX, you can:
1. Open the Keychain Access app (NOT the Password app)
1. At the bottom, you should see `Zscaler Root CA`. 
1. Right click and export as a `.pem` file and save 
1. `export NODE_EXTRA_CA_CERTS="/path/to/zscaler.pem"`, then try `npm playwright install` again.


### Running unit tests

- `mix test`

### Running playwright tests

In the `assets` directory:

- `npx playwright test` 

There are some useful flags you can add at the end of that command:
* `--grep @mutating` to run the tests tagged with `@mutating` (meaning they will persist something to the database)
* `--grep-invert @mutating` to run the tests _not_ tagged with `@mutating`
* `--ui` to run with the UI (good for debugging and developing tests)

### Running formatting and linting
- `mix check`

### Splunk logs

Any log lines prepended with `SPLUNK:` have Splunk alerts/alarms searching for the exact wording of the log. Please do not change these without modifiying the relevant Splunk alerts.


## Development

To start your Phoenix server:

- Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4010`](http://localhost:4010) from your browser.

Swagger docs for the API enpoints can be found at `/api/swagger`.

### Mobile development

You can access your server on your phone by making the following changes:

- In `config/dev.exs`, change `http: [ip: {127, 0, 0, 1}, port: 4010]` to `http: [ip: {0, 0, 0, 0}, port: 4010]`
- Restart your Phoenix server with this change
- Look up your local IP address. On OSX: `ipconfig getifaddr en0`
- On any device connected to your network, visit `{ip_address}:4010`

### Notes on Testing

- We use [ex machina](https://ex-machina.hexdocs.pm) and [mock](https://github.com/jjh42/mock) in our unit tests. Ex machina makes it easy
to build a given struct using a factory and optionally put it in the database for testing. The factories are defined in `test/support/factory.ex`. Mock can mock out any function, and also lets you assert whether the mock was called. We try to mock out all external API calls so our tests don't depend on anything from the outside.
- We also have integration tests with [playwright](https://www.npmjs.com/package/playwright). See above for how to run them.

### Notes on Configuration

`prod.exs` in `/config` and `config_env() == :prod` in `runtime.exs` run for all deployed environments, so if you want a config that is just for a subset of deployed environments, you have to specify that. However, in deployed environments, env vars can only be read in `runtime.exs`, and those are the only way to find out which environment we're currently in. If you try to read them in config.exs during compile time, they won't be available when you deploy. You can use the `SENTRY_ENV` environment variable to find out the name of the current environment when writing config in `runtime.exs`.
If you need to find out the current deployed environment in the app code, use `AlertsUI.config(:environment_name)`, because we try to avoid reading env vars directly in the code.

## Debugging/special routes

- Live Debugger: `:4007` local only by default, change in `mix.exs`

- LiveDashboard dashboard: `/dev/dashboard` enabled only locally by default, use config item `dev_routes` to change

- Oban dashboard: `/oban`

- Components: `/components`- you can go here and see all our colors and selectors and such

- Client side flags: `/_flags`- mediated by the [Laboratory](https://github.com/mbta/laboratory) library

- DB viewer: `/db`

- Skate detour viewer: `/detours_viewer`, or `/detours_viewer_json` for raw json

- Version: `/_version` shows currently deployed version

Note: most of these are role restricted

## Our Environments

- dev-green
  - sandbox environment, anything can be deployed here
  - main is automatically pushed here
  - pointed toward:
    - Skate dev
    - Trapeze test
    - Keycloak staging
    - API dev-green
- dev-orange
  - currently used for test alerts and QA
  - main is automatically pushed here
  - pointed toward: 
    - Skate prod
    - Trapeze prod
    - Keycloak staging
    - API dev
- staging
  - supposed to be as production-like as possible
  - main is automatically pushed here
  - used by MBTA teams to make test alerts
  - pointed toward: 
    - Skate dev
    - Trapeze prod
    - Keycloak staging
    - API prod
- prod
  - this is production
  - deployed automatically when a release is created and approved via [GitHub's release page](https://github.com/mbta/alerts_ui/releases).
  - If you need to roll back you can create a release for a previous tag
  - pointed toward: 
    - Skate prod
    - Trapeze prod
    - Keycloak prod
    - API prod

