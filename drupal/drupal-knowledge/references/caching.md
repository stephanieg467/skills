# Caching

Rules for every kind of output: HTML pages, JSON:API, GraphQL, and custom JSON.

Every cached result that depends on data needs three kinds of metadata:

- **Tags** say which data the output depends on. Saving that data invalidates the cache.
- **Contexts** say which request variations change the output (user, role, URL, language, store).
- **Max-age** says how long the output stays valid. `Cache::PERMANENT` is the default; `0` disables caching.

Add an entity's or config object's metadata instead of hand-writing tags:

```php
$metadata = CacheableMetadata::createFromObject($node);
$metadata->addCacheableDependency($config);
```

## Tag conventions

- `node:123` is one entity. Entities provide it through `getCacheTags()`.
- `node_list` invalidates on any node save; `node_list:article` (bundle-specific) invalidates only on article saves.
- `config:my_module.settings` is a config object.
- For custom data, invalidate your own tag with `Cache::invalidateTags(['my_module:thing'])` when the data changes.

## Rules

- Prefer tags over a short max-age. A max-age is a guess; a tag is exact.
- Use the narrowest context that is correct: `user.roles` or `user.permissions` instead of `user` wherever the output does not differ per user.
- A config override service (`ConfigFactoryOverrideInterface`) must return the override's own tags, contexts, and max-age from `getCacheableMetadata($name)`. Otherwise output built from the overridden value does not vary or invalidate with it.
- Access results carry cache metadata too. Return `AccessResult::allowedIfHasPermission(...)` and add `->addCacheableDependency()` for anything else the decision reads.

## Commerce

- Prices resolve against the customer, the store, and the time. Output that shows a price needs the `store` context. Add `user.roles` if price lists or promotions target roles.
- Use the `cart` context for output that depends on the current cart. It also adds the cart entities' tags.
- Time-based prices (promotions, scheduled price lists) report no max-age. If a price can change on a schedule, cap the max-age yourself.

## Debugging

- Enable `http.response.debug_cacheability_headers: true` in `development.services.yml` and inspect the `X-Drupal-Cache-Tags` and `X-Drupal-Cache-Contexts` response headers.
- `X-Drupal-Cache: HIT` is Internal Page Cache (anonymous users). `X-Drupal-Dynamic-Cache` is Dynamic Page Cache.
