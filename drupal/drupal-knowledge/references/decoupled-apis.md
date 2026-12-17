# Decoupled APIs

Cache and access rules for code that returns JSON:API, GraphQL, or custom JSON, and for sites that feed a Next.js front end through the `next` module. Checked against core 11.4, graphql 5.3, jsonapi_resources 1.10, and next 2.1.

## Contents

- Custom JSON endpoints
- JSON:API
- GraphQL
- Next.js revalidation

## Custom JSON endpoints

- A plain `JsonResponse` is never page-cached. That is safe but slow.
- A `CacheableJsonResponse` is cached by URL. Call `addCacheableDependency()` for each entity, config object, or `CacheableMetadata` the data depends on, and add every context the data varies by (`store`, `user.roles`, language). Switching from `JsonResponse` without adding contexts serves one user's, store's, or domain's data to everyone.

## JSON:API

- Core caches each entity's normalization in the `jsonapi_normalizations` bin, using the cacheability the field normalizers report. A computed field or custom normalizer that reports no tags or contexts goes stale.
- In a `jsonapi_resources` resource, build the response with `createJsonapiResponse()`. The controller rejects anything that is not a `ResourceResponse`.
- `createJsonapiResponse()` adds only the `url.query_args:fields` and `url.query_args:include` contexts. Unlike core JSON:API, it does not add `user.permissions`. Add `user`, `user.permissions`, or `session` yourself when the data depends on them.
- Passing `$check_access = FALSE` to `createIndividualDataFromEntity()` or `createCollectionDataFromEntities()` skips entity and field access checks. Pass `FALSE` only when the data is meant to be public regardless of access.

## GraphQL

- Results are cached permanently in the `graphql_results` bin, keyed by query, variables, and the cache contexts gathered while resolving. Caching is on by default for each server (the server's `caching` setting).
- Cache metadata is collected automatically only when a resolver returns an object that implements `CacheableDependencyInterface` (an entity, a config object). If a data producer returns a scalar or an array built from an entity, the current user, the store, or the domain, add the metadata to the `FieldContext` argument: `$field->addCacheableDependency($entity)` or `$field->addCacheContexts(['user'])`. Otherwise the result goes stale or leaks between users.
- A result with errors gets max-age `0`, but that does not keep it out of Internal Page Cache, which ignores max-age.
- The module blocks Page Cache and Dynamic Page Cache only for non-GET GraphQL requests. Anonymous GraphQL GET requests are page-cached by URL alone, whatever contexts or max-age the result carries.

## Next.js revalidation

The `next` module tells Next.js to revalidate pages. This is separate from Drupal cache-tag invalidation.

- Revalidation runs only on entity insert, update, and delete, and only for bundles that have a `next_entity_type_config`. It is dispatched when the request ends.
- The `path` revalidator sends the entity's own URL plus the configured additional paths. The `cache_tag` revalidator sends the entity's own tags and list tags.
- Neither revalidator follows references. Saving a paragraph, media item, product variation, or price list does not revalidate the node or product that shows it. Calling `Cache::invalidateTags()` never reaches Next.js.
- If a change must reach the front end through a referencing entity, check for a custom revalidator in the project first. If there is none, ask the user before adding one.
