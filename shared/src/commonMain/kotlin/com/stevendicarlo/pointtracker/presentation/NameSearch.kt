package com.stevendicarlo.pointtracker.presentation

/** Whether [name] contains [query], ignoring case and surrounding spaces. A blank query matches every name. */
internal fun nameMatches(name: String, query: String): Boolean = name.contains(query.trim(), ignoreCase = true)
