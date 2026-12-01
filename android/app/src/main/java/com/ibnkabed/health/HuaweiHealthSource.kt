package com.ibnkabed.health

import android.app.Activity
import android.content.Context
import android.content.Intent
import androidx.activity.result.contract.ActivityResultContract
import com.huawei.hmf.tasks.Task
import com.huawei.hms.hihealth.HuaweiHiHealth
import com.huawei.hms.hihealth.data.DataType
import com.huawei.hms.hihealth.data.HealthDataTypes
import com.huawei.hms.hihealth.data.Scopes
import kotlinx.coroutines.suspendCancellableCoroutine
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Watch data from the HUAWEI Health app through HUAWEI Health Kit (HMS Core). The user authorises the scopes below in
 * HUAWEI's own screen; HUAWEI grants these scopes to the app after the Health Kit review in AppGallery Connect, so until
 * then the request returns no data and the section falls back to an imported file.
 */
class HuaweiHealthSource(private val context: Context) : HealthSource {
    override val name = "HUAWEI Health"
    override val metrics = Metric.entries.toList()

    private val scopes = arrayOf(
        Scopes.HEALTHKIT_STEP_READ, Scopes.HEALTHKIT_SLEEP_READ, Scopes.HEALTHKIT_HEARTRATE_READ,
        Scopes.HEALTHKIT_STRENGTH_READ, Scopes.HEALTHKIT_STRESS_READ, Scopes.HEALTHKIT_OXYGEN_SATURATION_READ,
        Scopes.HEALTHKIT_BODYTEMPERATURE_READ, Scopes.HEALTHKIT_HISTORYDATA_OPEN_MONTH, // the 30 days before authorisation
    )

    /** HMS Core (HUAWEI Mobile Services) is what Health Kit runs on; it is present on HUAWEI phones. */
    override fun available(context: Context) = runCatching { context.packageManager.getPackageInfo("com.huawei.hwid", 0) }.isSuccess

    private suspend fun <T> Task<T>.await(): T = suspendCancellableCoroutine { c ->
        addOnSuccessListener { c.resume(it) }
        addOnFailureListener { c.resumeWithException(it) }
    }

    override suspend fun granted(): Boolean = available(context) &&
        runCatching { HuaweiHiHealth.getSettingController(context).getHealthAppAuthorization().await() }.getOrDefault(false)

    override fun permissionContract(): ActivityResultContract<Unit, Boolean> = object : ActivityResultContract<Unit, Boolean>() {
        override fun createIntent(context: Context, input: Unit): Intent =
            HuaweiHiHealth.getSettingController(context).requestAuthorizationIntent(scopes, true)
        override fun parseResult(resultCode: Int, intent: Intent?): Boolean = resultCode == Activity.RESULT_OK && intent != null &&
            runCatching { HuaweiHiHealth.getSettingController(context).parseHealthKitAuthResultFromIntent(intent).isSuccess }.getOrDefault(false)
    }

    private fun type(m: Metric): DataType? = when (m) {
        Metric.STEPS -> DataType.DT_CONTINUOUS_STEPS_DELTA
        Metric.SLEEP -> DataType.DT_CONTINUOUS_SLEEP
        Metric.HEART -> DataType.DT_INSTANTANEOUS_HEART_RATE
        Metric.RESTING_HEART -> DataType.DT_INSTANTANEOUS_RESTING_HEART_RATE
        Metric.EXERCISE -> DataType.DT_CONTINUOUS_EXERCISE_INTENSITY
        Metric.STRESS -> DataType.DT_INSTANTANEOUS_STRESS
        Metric.OXYGEN -> HealthDataTypes.DT_INSTANTANEOUS_SPO2
        Metric.SKIN_TEMP -> HealthDataTypes.DT_INSTANTANEOUS_SKIN_TEMPERATURE
        Metric.BREATHING -> null
    }

    /** Daily summation from Health Kit; each sample point is one day, its value the average field when there is one. */
    override suspend fun read(metric: Metric, days: Int): List<DayValue> {
        val t = type(metric) ?: return emptyList()
        val fmt = DateTimeFormatter.BASIC_ISO_DATE
        val start = LocalDate.now().minusDays(days.toLong() - 1).format(fmt).toInt()
        val end = LocalDate.now().format(fmt).toInt()
        val set = HuaweiHiHealth.getDataController(context).readDailySummation(t, start, end).await()
        val zone = ZoneId.systemDefault()
        return set.samplePoints.mapNotNull { p ->
            val values = p.fieldValues
            val v = (values.entries.firstOrNull { it.key.contains("avg", true) } ?: values.entries.firstOrNull())?.value ?: return@mapNotNull null
            val num = runCatching { v.asDoubleValue() }.recoverCatching { v.asFloatValue().toDouble() }.recoverCatching { v.asIntValue().toDouble() }
                .recoverCatching { v.asLongValue().toDouble() }.getOrNull() ?: return@mapNotNull null
            val date = Instant.ofEpochMilli(p.getStartTime(TimeUnit.MILLISECONDS)).atZone(zone).toLocalDate()
            DayValue(date, if (metric == Metric.SLEEP && num > 24) num / 60.0 else num)
        }.sortedBy { it.date }
    }
}
