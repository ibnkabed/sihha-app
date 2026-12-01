package com.ibnkabed.health

import android.content.Context

/** The AppGallery build reads watch data from the HUAWEI Health app through Health Kit. */
fun healthSource(context: Context): HealthSource? = HuaweiHealthSource(context)
