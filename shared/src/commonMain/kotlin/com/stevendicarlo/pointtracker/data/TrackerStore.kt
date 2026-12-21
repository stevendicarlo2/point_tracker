package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.TrackerData

/** Persistence adapter for [TrackerData]. Implementations throw [TrackerStoreException] on any failure. */
interface TrackerStore {
    /** Returns null when nothing has been saved yet. */
    fun load(): TrackerData?

    fun save(data: TrackerData)
}

class TrackerStoreException(message: String, cause: Throwable? = null) : Exception(message, cause)
