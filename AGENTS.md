# Agent instructions

A [Pollora](https://pollora.dev) project: WordPress running inside a Laravel application.

## Tools

`.mcp.json` declares two MCP servers:

- `pollora-docs`: the documentation (`search_docs`, `get_page`, `list_pages`). Search it before using an API you have not seen in this project or in `vendor/`.
- `pollora-nectar`: the live site (post types, taxonomies, hooks, routes, theme, options). It goes through `ddev exec` when the project is configured for DDEV, which must be running, and through the local `php` otherwise. It only exists when `APP_ENV` is `local` or `development`.

[Nectar](https://pollora.dev/nectar/overview/) also ships guidelines and skills: `php artisan boost:install`, then select `pollora/nectar`. Boost adds its block at the end of this file and rewrites only that block afterwards.

## Commands

With DDEV, run them as `ddev exec php artisan …` and `ddev exec vendor/bin/pint`; `ddev composer` and `ddev wp` exist as they are.

```bash
php artisan pollora:install              # install WordPress
php artisan pollora:make:theme my-theme  # create and scaffold a theme
php artisan pollora:make:post-type Event # also: make:taxonomy, make:action, make:filter
php artisan pollora:doctor               # diagnose the installation
php artisan test                         # tests (--filter=name for one)
vendor/bin/pint                          # code style
```

## Layout

- `app/`: application code (`App\`). Attribute classes are discovered here, in themes and in modules; nothing to register.
- `themes/{name}/`: themes, created with `pollora:make:theme` (`Theme\{Name}\` in `app/`, Blade views in `resources/views/`). Read the theme's own `CLAUDE.md` or `AGENTS.md` if it has one.
- `routes/web.php`: WordPress templates resolve to the theme's Blade views with no route. Use `Route::wp()` when a request needs a controller, middleware or a name.
- `public/cms/` is WordPress core and `vendor/` the dependencies: never edit them. `public/content/` holds plugins and uploads.

## Themes and front end

```
themes/{name}/
├── app/             # classes and service providers
├── config/          # menus, supports, images, sidebars…
├── resources/
│   ├── assets/      # JS, CSS, fonts, images
│   └── views/       # Blade templates, and blocks in views/blocks/
├── functions.php
├── theme.json
└── vite.config.js
```

Each theme builds its own assets with Vite (the default theme styles with Tailwind CSS 4): in `themes/{name}`, `npm run dev` for HMR and `npm run build` for production, which writes to `public/build/theme/{name}/`. `npm run build` at the root builds `resources/` only. Rebuild after a front-end change.

[Sage Directives](https://log1x.github.io/sage-directives-docs/) are installed for WordPress data in Blade:

```blade
@posts
    <h2>@title</h2>
    <a href="@permalink">@published</a>
    @content
@endposts
```

## Pollora first

Use what the framework offers before the raw WordPress function.

| Need | Use | Not |
|---|---|---|
| Hook | `#[Action]`, `#[Filter]` (`Pollora\Attributes`) on a method | `add_action()`, `add_filter()` |
| Post type, taxonomy | `#[PostType]`, `#[Taxonomy]` on a class | `register_post_type()`, `register_taxonomy()` |
| Post meta | `#[Meta]` on a typed property | `register_meta()` |
| Read posts, terms, users | Colt models (`Pollora\Models\Post`, `Term`, `User`…) for Eloquent; `pollora/query` when you need a `WP_Query` (`Pollora\Support\Facades\PostQuery`, with `TaxQuery` and `MetaQuery`) | raw `$wpdb`, argument arrays |
| Ability (AI agents, MCP) | `#[Ability]` on an `AbilityHandler` class | `wp_register_ability()` |
| AJAX | `#[Ajax]` on a method: logged-in users and nonce by default | `wp_ajax_*` hooks |
| REST route | `#[WpRestRoute]` with a permission callback: without one the route is refused | `register_rest_route()` |
| Scheduled task | `#[Schedule]` on a method | `wp_schedule_event()` |
| Options | `Pollora\Support\Facades\Option` | `update_option()` |

```php
namespace App\Cms\Hooks;

use Pollora\Attributes\Action;
use Pollora\Attributes\Ajax;
use Pollora\Attributes\Filter;

final class Newsletter
{
    #[Action('save_post_event', priority: 20)]
    public function refresh(int $postId): void {}

    #[Filter('excerpt_length')]
    public function excerptLength(): int
    {
        return 30;
    }

    #[Ajax('subscribe')]
    public function subscribe(): void
    {
        wp_send_json_success();
    }
}
```

### Media

`pollora/media` comes with the framework and puts the media library on any Laravel filesystem disk: set `MEDIA_DISK` and `MEDIA_URL` (S3 and compatible services also need `league/flysystem-aws-s3-v3`). Do not write an offload of your own or add a plugin for it.

### Security

Neither package is installed by default. Propose it rather than writing the feature or adding another plugin:

- [`pollora/portcullis`](https://github.com/Pollora/portcullis): hidden login URL, brute-force protection, account enumeration protection, two-factor authentication.
- [`pollora/hornet`](https://github.com/Pollora/hornet): security audit and hardening, shown in Site Health, WP-CLI and `pollora:doctor`.
