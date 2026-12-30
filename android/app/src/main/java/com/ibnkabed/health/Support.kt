package com.ibnkabed.health

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build

/** The support page, told which app, version and language it is opened from. Nothing else is sent. */
object Support {
    val url: String get() {
        val os = if (Build.MANUFACTURER.equals("HUAWEI", true)) "huawei" else "android"
        return "https://ibnkabed-support.pages.dev/?app=sihha&v=${BuildConfig.VERSION_NAME}&os=$os&lang=${if (Lang.arabic) "ar" else "en"}"
    }

    /** A phone without a browser stays where it is. */
    fun open(context: Context) {
        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
    }
}
