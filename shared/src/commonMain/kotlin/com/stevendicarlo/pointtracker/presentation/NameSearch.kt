package com.stevendicarlo.pointtracker.presentation

/** Whether [name] contains [query], ignoring case and surrounding spaces. A blank query matches every name. */
internal fun nameMatches(name: String, query: String): Boolean = name.contains(query.trim(), ignoreCase = true)

internal fun <T> List<T>.matchingNames(query: String, name: (T) -> String): List<T> =
    filter { nameMatches(name(it), query) }

/** Suggest up to five eligible matches in the list's existing order, only once typing begins. */
internal fun <T> List<T>.suggestedNames(query: String, name: (T) -> String): List<T> =
    if (query.isBlank()) emptyList() else matchingNames(query, name).take(5)
