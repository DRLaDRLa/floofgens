<div align="center">
  <img src="public/images/github-logo.svg" width="150" height="150" align="left">
  <div align="left">
    <h3>floofgens</h3>
    <a href="https://github.com/DRLaDRLa/floofgens/releases">
      <img src="https://img.shields.io/github/v/release/DRLaDRLa/floofgens?label=version&style=flat-square" alt="Releases" />
    </a><br />
    <a href="https://github.com/DRLaDRLa/floofgens/issues">
      <img src="https://img.shields.io/github/issues/DRLaDRLa/floofgens?label=open%20issues&style=flat-square" alt="Issues" />
    </a><br />
    <a href="https://github.com/DRLaDRLa/floofgens/pulls">
      <img src="https://img.shields.io/github/issues-pr/DRLaDRLa/floofgens?style=flat-square" alt="Pull Requests" />
    </a><br />
    <a href="https://github.com/DRLaDRLa/floofgens/commits/master/">
      <img src="https://img.shields.io/github/check-runs/DRLaDRLa/floofgens/master?style=flat-square" alt="GitHub branch check runs" />
    </a><br />
  </div>
</div>
<br />

The source code that powers [floofgens.net](https://floofgens.net).

* [Development setup](#development-setup)
* [Testing and linting](#development-tools)
* [Contributing](#contributing)
* [Production setup](#production-setup)

## Development Setup

### Prerequisites

* The latest version of Docker ([download](https://docs.docker.com/get-docker)).
* The latest version of Docker Compose ([download](https://docs.docker.com/compose/install)).
* Git ([download](https://git-scm.com/downloads)).

On Windows, Docker Compose is already included with Docker. On Linux and macOS, you can probably use your package manager.

### Installation

1. Download and install the [prerequisites](#prerequisites).
1. Clone the repo with `git clone https://github.com/DRLaDRLa/floofgens.git`.
1. `cd` into the repo.
1. Copy the sample environment file with `cp .env.sample .env`. If you want to be able to run stock Glutamate at the same time, make these changes:
    ```
    EXPOSED_SERVER_PORT=3001
    EXPOSED_POSTGRES_PORT=34518
    EXPOSED_REDIS_PORT=6378
    ```
    The website will be available at `http://localhost:3001` instead of `:3000`.
1. WSL only: run the following commands:
    ```shell
    git config core.fileMode false
    cp -ru hooks/ .git
    ```
    This resolves permission issues, and sets up a hook that resets file permissions to what they are supposed to be in the future.
1. Run the following commands:
    ```shell
    docker compose run --rm e621 /app/bin/setup
    docker compose up
    ```
    After the first run, only `docker compose up` is needed to bring up the containers.
1. To confirm the installation worked, open `http://localhost:3000` in a web browser and check that the site loads. An admin account has been created automatically: the username is `admin` and the password is `hexerade`.

Note: when gems or JS packages are updated, run `docker compose build` to reflect them in the container.

### Sample content

By default, the site has no content. For testing purposes, you can generate some:

```shell
docker exec -it floofgens-e621-1 /app/bin/populate
```

The command can be run multiple times to generate more content.

For realistic data, download the site's [database exports](https://floofgens.net/db_exports) into `db/exports/` and import from them:

```shell
docker exec -it floofgens-e621-1 /app/bin/populate exports:load tags wiki artists burs
docker exec -it floofgens-e621-1 /app/bin/populate posts COUNT=10000
```

[db/populate/README.md](/db/populate/README.md) lists every task and option, including how to get real images instead of placeholders.

### Dev Container

This repo provides a Dev Container configuration. You can use something like the [Dev Container extension for VSCode](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) to make use of it. Install it, open the folder in VSCode, and click the button in the bottom right to open the folder in the Dev Container.

### Database access

The PostgreSQL server accepts outside connections, so you can use a local client with it. Connect to `localhost:34517`, database `e621_development`, user `e621`. Leave the password blank; anything will work.

### Troubleshooting

#### <a id="docker-troubleshooting"></a>I followed the above instructions but it doesn't work, what should I do?

1. Run `docker compose down -v` to remove all volumes.
1. Run `docker compose build --no-cache` to rebuild the image from scratch.
1. Run the setup commands from the last steps of the [installation](#installation) again.

#### <a id="windows-executable-bit"></a>Why are there a bunch of changes I can't revert?

You're most likely using Windows. Tell Git to stop tracking file mode changes:

```shell
git config core.fileMode false
```

### TrueNAS / local server installation

If you deploy this Docker image to an external or local server, change the `DANBOORU_HOST` variable in `docker-compose.yml` to the IP of your server. Otherwise, you will not be able to access the site, or the image links will be broken.

On TrueNAS and other NAS boxes, use the shell itself to set the repo up. After that, you can manage the images, variables and config with Portainer or Dockge.

### Local DText gem

You may want to test changes made to the [DText gem](https://github.com/e621ng/dtext) on a local instance.
You are recommended to reconsider and rethink your life choices.

If you are sure that you want to do this, follow these steps.

1. Clone the repo into a `vendor` directory, for example `~/floofgens/vendor/dtext/`:
    ```shell
    cd ~/floofgens
    mkdir vendor && cd vendor
    git clone https://github.com/e621ng/dtext.git  # substitute your local fork as needed
    ```
1. Rebuild the container:
    ```shell
    cd ~/floofgens
    docker compose build --no-cache
    ```
1. Reset the Gemfile.lock with `git checkout HEAD -- Gemfile.lock`.
   This is not required, but it prevents you from accidentally committing bad changes.
1. Set `LOCAL_DTEXT=true` in the `.env` file.

The DText gem is now compiled automatically whenever the Docker container starts.

Set `LOCAL_DTEXT` back to `false` and rebuild the container whenever you are not actively working on the DText repo.

## <a id="development-tools"></a>Testing and Linting

### Test suite

The Ruby test suite runs in parallel using `parallel_tests`. Before running it for the first time, or after a schema change, set up the parallel test databases:

```shell
docker compose run --rm --entrypoint bin/rake rspec parallel:create
docker compose run --rm --entrypoint bin/rake rspec parallel:load_schema
docker compose run --rm --entrypoint bin/rake rspec parallel:seed
```

Then run the suite:

```shell
docker compose run --rm rspec
```

This defaults to 4 parallel workers. Override with `PARALLEL_TEST_PROCESSORS`:

```shell
PARALLEL_TEST_PROCESSORS=8 docker compose run --rm rspec
```

The JavaScript/TypeScript test suite runs with `docker compose run --rm vitest`.

### Linters

* `docker compose run --rm rubocop` lints the Ruby code.
* `docker compose run --rm eslint` lints the JavaScript/TypeScript code.

## Contributing

Pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening one. In short:

* Changes must be tested locally before submission.
* Any use of AI tools must be disclosed, and the human submitting the pull request is fully responsible for it.

## Production Setup

Installation follows the same steps as the Docker Compose file. Ubuntu 26.04 is the current installation target.
There is no script that performs these steps for you, as you need to split them up to match your infrastructure.

Running a single-machine install in production is possible, but is likely to be somewhat sluggish due to disk contention between PostgreSQL and OpenSearch.
Minimum RAM is 4GB. You will need to adjust values in config files to match how much RAM is available.

If you are targeting more than a hundred thousand posts and reasonable user volumes, you probably want to procure yourself a database server. See tuning guides for PostgreSQL and OpenSearch for help planning these requirements.

### Production troubleshooting

These instructions won't work for everyone. If your setup is not working:

1. Test the database. Make sure you can connect to it using `psql`, and that the tables exist. If this fails, you need to work on correctly installing PostgreSQL, importing the initial schema, and running the migrations.
1. Test the Rails database connection by using the Rails console. Run `Post.count` to make sure Rails can connect to the database. If this fails, you need to make sure your Danbooru configuration files are correct.
1. Test Nginx to make sure it's working correctly. You may need to debug your Nginx configuration file.
1. Check all log files.
