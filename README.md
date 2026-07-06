# schema.org aligned CMS Frontend (Ruby)

[![Tests](https://github.com/ericbinek/cms-frontend-ruby-ssr/actions/workflows/test.yml/badge.svg)](https://github.com/ericbinek/cms-frontend-ruby-ssr/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)
![Status](https://img.shields.io/badge/status-work_in_progress-orange.svg)
![Build in public](https://img.shields.io/badge/build-in_public-ff69b4.svg)
![PRs welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)
![Ruby 3.4](https://img.shields.io/badge/Ruby-3.4-red.svg)

A server rendered web frontend for a schema.org aligned CMS, written in plain Ruby 3.4.

There is no `Gemfile` and no bundler step. It serves semantic HTML from a hand-written HTTP/1.1 layer over `socket`/`TCPServer`, with no template engine and no build step. WEBrick is deliberately avoided.

It renders read-only list and detail views for 14 schema.org entity types such as BlogPosting, Person, and Organization, reading from the CMS API over HTTP. Content is managed through the separate admin interface.

A conformance test suite defines the markup and behavior.

## Status: work in progress (v0.1.0)

This is an ongoing build-in-public project, shared only for community and communication purposes. Do not deploy it in production. Do not rely on its interfaces or data format remaining stable.

## No bundler

There is no `Gemfile` and nothing to `bundle install`. The whole thing is Ruby's core and standard library: `socket`, `net/http`, `json`, `minitest`. Run it with the system `ruby`.

## Requirements

- Ruby 3.4 or newer

## Installation

```sh
git clone https://github.com/ericbinek/cms-frontend-ruby-ssr.git
cd cms-frontend-ruby-ssr
cp .env.example .env
```

## Running

```sh
ruby src/server.rb
```

The server listens on `PORT` (default 4016).

## Usage

Open http://localhost:4016/ in a browser. Each entity has a list view at `/<plural>`
and a detail view at `/<plural>/:id`. The frontend is read-only; content is managed through the admin interface.

Configure the upstream API via the `API_BASE_URL` environment variable.

## Entities

- `BlogPosting`
- `Person`
- `Organization`
- `WebPage`
- `ImageObject`
- `VideoObject`
- `AudioObject`
- `CategoryCode`
- `CategoryCodeSet`
- `DefinedTerm`
- `DefinedTermSet`
- `Comment`
- `WebSite`
- `SiteNavigationElement`

## Testing

```sh
ruby -e "Dir.glob('test/*_test.rb').sort.each { |f| require File.expand_path(f) }"
```

## Contributing

Contributions are welcome. This is a build-in-public project, so issues, questions, and ideas count as much as pull requests. If you send code, keep it on Ruby's core and standard library with no new dependencies, and keep the conformance suite green, since the tests are the contract.

See [CONTRIBUTING.md](CONTRIBUTING.md) for the full guidelines.

## License

MIT. See [LICENSE](LICENSE).
