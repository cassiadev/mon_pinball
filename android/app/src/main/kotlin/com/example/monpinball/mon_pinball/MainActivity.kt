package com.example.monpinball.mon_pinball

import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.view.WindowInsets
import io.flutter.embedding.android.FlutterActivity
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private var lastExclusionRects: List<Rect>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val decorView = window.decorView
            decorView.addOnLayoutChangeListener { view, _, _, _, _, _, _, _, _ ->
                updateFlipperGestureExclusion(view, view.rootWindowInsets)
            }
            decorView.setOnApplyWindowInsetsListener { view, insets ->
                updateFlipperGestureExclusion(view, insets)
                view.onApplyWindowInsets(insets)
            }
            decorView.post {
                updateFlipperGestureExclusion(decorView, decorView.rootWindowInsets)
            }
        }
    }

    /**
     * Excludes the lower 200dp above the navigation bar along both left and
     * right edges (the Android OS maximum per edge) from system back-swipe
     * gestures so rapid flipper and plunger taps near the screen corners do
     * not accidentally pause the run.
     */
    private fun updateFlipperGestureExclusion(
        view: android.view.View,
        insets: WindowInsets?,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val width = view.width
        val height = view.height
        if (width <= 0 || height <= 0) return

        val density = resources.displayMetrics.density
        val resolvedInsets = insets ?: view.rootWindowInsets
        val bottomInset = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            resolvedInsets?.getInsets(WindowInsets.Type.navigationBars())?.bottom ?: 0
        } else {
            @Suppress("DEPRECATION")
            resolvedInsets?.systemWindowInsetBottom ?: 0
        }
        val bottom = max(0, height - bottomInset)
        val exclusionHeight = min(bottom, (200f * density).roundToInt())
        val exclusionWidth = min(width / 3, (64f * density).roundToInt())
        val top = bottom - exclusionHeight

        val rects = listOf(
            Rect(0, top, exclusionWidth, bottom),
            Rect(width - exclusionWidth, top, width, bottom),
        )
        if (rects != lastExclusionRects) {
            lastExclusionRects = rects
            view.systemGestureExclusionRects = rects
        }
    }
}
