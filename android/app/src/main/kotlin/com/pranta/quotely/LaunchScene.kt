package com.pranta.quotely

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Shader
import android.view.View
import android.view.animation.LinearInterpolator
import android.view.animation.PathInterpolator
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/**
 * The end of the launch: the sun leaves the book in the logo and comes up
 * over the app's lake (the moon, at night), then the page dissolves into the
 * app.
 *
 * First: the sun, then the far ridge, the near ones and the trees.
 * Drives it: Flutter's first frame, so it never plays over an app that is
 * not ready. Ends: the layers settle, the book goes, and all of it fades.
 *
 * At [progress] 0 it is exactly the still launch screen (drawable/launch_mark
 * on the page colour), so it can take over from it unseen. Drawn from shapes:
 * sharp on every screen, no bitmaps. ios/Runner/LaunchScene.swift draws the
 * same scene: keep the two alike.
 */
class LaunchScene(context: Context) : View(context) {
    private val night = resources.configuration.uiMode and
        Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES

    private val page = if (night) 0xFF171623.toInt() else 0xFFFAF6F0.toInt()
    private val glow = if (night) 0xFF9A6684.toInt() else 0xFFFDB992.toInt()
    private val haze = if (night) 0xFF393359.toInt() else 0xFFFFE1BD.toInt()
    private val disc = if (night) 0xFFFFE9C7.toInt() else 0xFFED6143.toInt()
    private val water = if (night) 0xFF53416B.toInt() else 0xFF89B8B2.toInt()
    private val ridges = if (night) {
        intArrayOf(0xFF946781.toInt(), 0xFF62527C.toInt(), 0xFF40395C.toInt())
    } else {
        intArrayOf(0xFFE28D72.toInt(), 0xFFAF6264.toInt(), 0xFF754860.toInt())
    }
    private val trees = if (night) {
        intArrayOf(0xFF282842.toInt(), 0xFF11101B.toInt())
    } else {
        intArrayOf(0xFF463E59.toInt(), 0xFF272034.toInt())
    }

    private val leftPage = context.getColor(R.color.launch_page_left)
    private val rightPage = context.getColor(R.color.launch_page_right)

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val sky = Paint()
    private val lake = Paint()
    private val ridgePaths = List(3) { Path() }
    private val treePaths = List(2) { Path() }
    private var horizon = 0f

    /** The logo's 100-unit box, as in launch_mark.xml: 112dp for its 72. */
    private val unit = 112f / 72f * resources.displayMetrics.density
    private val page1 = bookPage(-1)
    private val page2 = bookPage(1)

    /** 0: only the page. 1: the finished scene. */
    var progress = 0f
        set(value) {
            field = value
            invalidate()
        }

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        if (w == 0 || h == 0) return
        horizon = h * 0.7f
        val clear = page and 0x00FFFFFF
        sky.shader = LinearGradient(
            0f, h * 0.3f, 0f, horizon,
            intArrayOf(clear, haze, glow), floatArrayOf(0f, .55f, 1f), Shader.TileMode.CLAMP,
        )
        lake.shader = LinearGradient(
            0f, horizon, 0f, h.toFloat(), water, page, Shader.TileMode.CLAMP,
        )
        // Everything is sized from the shorter side, so a landscape tablet
        // gets a wider valley, not a stretched one.
        val u = min(w, h).toFloat()
        val middle = w / 2f
        val step = u / 90f
        ridgePaths.forEachIndexed { i, path ->
            path.rewind()
            path.moveTo(0f, horizon)
            var x = 0f
            while (x <= w + step) {
                val d = (x - middle) / u
                val y = .055f + (2 - i) * .05f + min(abs(d), 1f) * .13f +
                    .018f * sin(d * 11f + i * 2f) + .011f * sin(d * 23f + i) + .005f * sin(d * 47f)
                path.lineTo(x, horizon - y * u)
                x += step
            }
            path.lineTo(x, horizon)
            path.close()
        }
        treePaths.forEachIndexed { i, path ->
            path.rewind()
            for (side in intArrayOf(-1, 1)) {
                val start = (if (i == 0) .17f else .33f) + if (side < 0) .02f else 0f
                val top = horizon + (if (i == 0) .07f else .19f) * u
                val shore = { d: Float -> top - min(.34f * (d - start), .22f) * u }
                path.moveTo(middle + side * start * u, top)
                var d = start
                var n = 0
                while (middle + d * u <= w + u * .1f) {
                    // A fixed, uneven rhythm: the same trees on every launch.
                    val tall = (.028f + .05f * abs(sin(n * 12.9898f + i * 4f)).pow(1.4f)) *
                        min(1f, (d - start) / .12f + .12f) * u
                    val x = middle + side * d * u
                    val y = shore(d)
                    path.lineTo(x - side * tall * .02f, y)
                    path.lineTo(x + side * tall * .20f, y - tall)
                    path.lineTo(x + side * tall * .42f, y)
                    d += tall * .42f / u + .002f
                    n++
                }
                // The bank narrows to a point where it runs out into the lake.
                path.lineTo(middle + side * d * u, top + (if (i == 0) .06f else .22f) * u)
                path.quadTo(
                    middle + side * (start + .16f) * u, top + (if (i == 0) .035f else .07f) * u,
                    middle + side * start * u, top,
                )
                path.close()
            }
        }
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        val u = min(w, h)
        canvas.drawColor(page)
        val light = part(0f, .55f)
        if (light > 0f) {
            sky.alpha = (255 * light).toInt()
            canvas.drawRect(0f, 0f, w, horizon, sky)
        }

        // One sun throughout: it starts in the book and ends over the valley.
        val rise = part(0f, .9f)
        paint.color = disc
        canvas.drawCircle(
            w / 2, h / 2 - (12 + 44 * rise) * unit, 17 * unit * (1 + .3f * rise), paint,
        )

        if (light > 0f) {
            canvas.save()
            canvas.clipRect(0f, 0f, w, horizon)
            for (i in 0..2) {
                canvas.save()
                canvas.translate(0f, u * .36f * (1 - part(.06f + i * .07f, .76f + i * .07f)))
                paint.color = ridges[i]
                canvas.drawPath(ridgePaths[i], paint)
                canvas.restore()
            }
            canvas.restore()

            lake.alpha = (255 * light).toInt()
            canvas.drawRect(0f, horizon, w, h, lake)
            // Its reflection widens as it clears the ridge.
            val glint = part(.3f, 1f)
            paint.color = disc
            for (n in 0 until 16) {
                val half = u * (.02f + .055f * abs(sin(n * 7.3f))) * glint
                val x = w / 2 + u * .035f * sin(n * 3.1f)
                val y = horizon + u * (.018f + n * .0165f)
                paint.alpha = (220 * glint * (1 - n / 18f)).toInt()
                canvas.drawRect(x - half, y, x + half, y + u * .0032f, paint)
            }
            for (i in 0..1) {
                canvas.save()
                canvas.translate(
                    0f, (h - horizon) * (1.5f + i * .3f) * (1 - part(.14f + i * .06f, .94f + i * .06f)),
                )
                paint.color = trees[i]
                canvas.drawPath(treePaths[i], paint)
                canvas.restore()
            }
        }

        canvas.save()
        canvas.translate(w / 2, h / 2)
        canvas.scale(unit, unit)
        paint.color = leftPage
        canvas.drawPath(page1, paint)
        paint.color = rightPage
        canvas.drawPath(page2, paint)
        paint.color = page
        canvas.drawRect(-.8f, -3f, .8f, 29f, paint)
        canvas.restore()
    }

    /** One page of the logo about its centre; [side] -1 is the left. */
    private fun bookPage(side: Int) = Path().apply {
        moveTo(0f, -3f)
        cubicTo(side * 8f, -12f, side * 23f, -14f, side * 36f, -9f)
        lineTo(side * 36f, 23f)
        cubicTo(side * 23f, 18f, side * 8f, 20f, 0f, 29f)
        close()
    }

    /** [progress] within its own window, eased out. */
    private fun part(from: Float, to: Float): Float =
        settle.getInterpolation(((progress - from) / (to - from)).coerceIn(0f, 1f))

    companion object {
        private const val RISE = 760L
        private const val DISSOLVE = 260L
        private val settle = PathInterpolator(.16f, .84f, .3f, 1f)

        /**
         * Plays [scene], fades out [cover], which holds it, and calls [done].
         * With animations off it goes straight to [done].
         */
        fun play(cover: View, scene: LaunchScene, done: () -> Unit) {
            if (!ValueAnimator.areAnimatorsEnabled() || !cover.isAttachedToWindow) {
                done()
                return
            }
            ValueAnimator.ofFloat(0f, 1f).apply {
                duration = RISE
                interpolator = LinearInterpolator()
                addUpdateListener { scene.progress = it.animatedValue as Float }
                start()
            }
            // The dissolve starts as the last layer settles, not after it.
            cover.animate().alpha(0f).setStartDelay(RISE - 80).setDuration(DISSOLVE)
                .setListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        cover.animate().setListener(null)
                        done()
                    }
                }).start()
        }
    }
}
