package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.TrackerData

/** Keeps data only for the lifetime of the process. Used for UI tests so they never touch saved data. */
class InMemoryTrackerStore(private var data: TrackerData? = null) : TrackerStore {
    override fun load(): TrackerData? = data

    override fun save(data: TrackerData) {
        this.data = data
    }
}
