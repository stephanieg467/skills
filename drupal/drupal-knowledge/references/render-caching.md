# Render caching

Cache rules for code that builds HTML through render arrays: controllers, blocks, field formatters, preprocess functions.

## Render arrays

```php
$build = [
  '#theme' => 'item_list',
  '#items' => $items,
  '#cache' => [
    'tags' => ['node_list:article'],
    'contexts' => ['user.permissions', 'url.query_args:page'],
  ],
];
CacheableMetadata::createFromObject($node)->applyTo($build);
```

- Cache metadata only bubbles when it is attached to the render array that is actually rendered. Metadata on a variable you return separately is lost.
- Max-age bubbles minimum-wins: one child with max-age `0` makes the whole parent, and usually the page, uncacheable. Personalized parts belong in lazy builders for this reason.
- A `user` context on a block makes it uncacheable across users. For small per-user parts, use a `#lazy_builder` so the rest of the page stays cached.
- Without `#cache['keys']`, an array's metadata still bubbles up, but the array is not render-cached on its own. Add keys only to expensive subtrees worth caching separately.
- Set `#access` to an `AccessResult`, not a boolean. A boolean drops the access check's cacheability; the object's metadata merges into the render tree.

## Lazy builders

```php
$build['cart'] = [
  '#lazy_builder' => ['my_module.cart_builder:build', [$user->id()]],
  '#create_placeholder' => TRUE,
];
```

- Arguments must be scalars (string, int, float, bool, `NULL`). Pass an entity ID and load the entity in the callback.
- The callback service must implement `TrustedCallbackInterface` and list the method in `trustedCallbacks()`.

## Controllers and rendering

- HTML controllers return render arrays. `new Response($html)` discards all cache metadata.
- Outside a request (Drush, cron, queue workers), render with `renderInIsolation()`, not `render()`. `render()` throws a `LogicException` when no render context exists.
