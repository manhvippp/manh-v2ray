package com.v2ray.ang.ui.mobile.base

import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.appcompat.app.AppCompatActivity
import androidx.compose.runtime.Composable
import com.v2ray.ang.handler.AppLocaleManager
import com.v2ray.ang.handler.SoundFx
import com.v2ray.ang.ui.mobile.compose.AppTheme

abstract class BaseComponentActivity : AppCompatActivity() {
    private var cat: android.widget.TextView? = null

    /** A cat shows under the finger, follows it, and floats away when it lifts. The touch itself goes on as before. */
    override fun dispatchTouchEvent(ev: android.view.MotionEvent): Boolean {
        when (ev.actionMasked) {
            android.view.MotionEvent.ACTION_DOWN -> {
                releaseCat()
                showCat()
                moveCat(ev.rawX, ev.rawY)
            }
            android.view.MotionEvent.ACTION_MOVE -> moveCat(ev.rawX, ev.rawY)
            android.view.MotionEvent.ACTION_UP,
            android.view.MotionEvent.ACTION_CANCEL -> releaseCat()
        }
        return super.dispatchTouchEvent(ev)
    }

    private fun catSize(): Int = (48 * resources.displayMetrics.density).toInt()

    private fun showCat() {
        val root = window.decorView as? android.view.ViewGroup ?: return
        val view = android.widget.TextView(this).apply {
            text = "\uD83D\uDE3A"
            textSize = 30f
            gravity = android.view.Gravity.CENTER
            importantForAccessibility = android.view.View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        root.addView(view, android.widget.FrameLayout.LayoutParams(catSize(), catSize()))
        cat = view
    }

    private fun moveCat(x: Float, y: Float) {
        val view = cat ?: return
        val root = view.parent as? android.view.View ?: return
        val origin = IntArray(2).also { root.getLocationOnScreen(it) }
        view.translationX = x - origin[0] - catSize() / 2f
        // A little above the finger, so that the finger does not hide it.
        view.translationY = y - origin[1] - catSize()
    }

    private fun releaseCat() {
        val view = cat ?: return
        cat = null
        view.animate()
            .translationYBy(-catSize().toFloat())
            .alpha(0f)
            .setDuration(400)
            .withEndAction { (view.parent as? android.view.ViewGroup)?.removeView(view) }
            .start()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AppLocaleManager.onActivityCreated(this)
        enableEdgeToEdge()
        SoundFx.prepare(this)
        setContent {
            AppTheme {
                ScreenContent()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        SoundFx.inFront = true
    }

    override fun onPause() {
        SoundFx.inFront = false
        super.onPause()
    }

    @Composable
    protected abstract fun ScreenContent()
}