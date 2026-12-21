# Astral Journey

A Vedic astrology app for the web, iPhone and iPad with an MCP server.
AstralEngine uses [Nirayana](https://github.com/nirayana/nirayana-public) and NASA JPL DE440s.

## Web

With Swift 6 and Python 3.10 or newer on macOS, run these commands from the repository root.

```sh
swift build --package-path web --scratch-path build/web -c release --only-use-versions-from-resolved-file
python3 -B web/serve.py
```

Open <http://127.0.0.1:8766/>. Enter birth details or load Princess Diana’s sample chart.
Saved charts stay in your browser. The local server receives the details when it computes a chart.
Run `python3 -B web/test_chart.py` after building.

## iPhone and iPad

Open `ios/AstralJourney.xcodeproj` in Xcode and select a simulator. Configure your own
signing team and capabilities for a device build. Run
`swift test --package-path ios/AstralKit -c release` for the Swift package tests.

## MCP

Build the engine as above. In a Python virtual environment, install with
`python -m pip install -e '.[mcp]'`, then configure your client to run `astral-mcp` over stdio.

## License

Astral Journey is licensed under [AGPL-3.0-or-later](LICENSE).
See the [credits](website/credits/index.html) for third-party data and components.
