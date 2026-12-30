package com.v2ray.ang.ui.mobile.main.component

import androidx.annotation.DrawableRes
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.layer.GraphicsLayer
import com.v2ray.ang.ui.mobile.compose.LocalPictureLayer
import com.v2ray.ang.ui.mobile.compose.canBlur
import com.v2ray.ang.ui.mobile.compose.frosted
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.v2ray.ang.R
import com.v2ray.ang.dto.SubscriptionSummary
import com.v2ray.ang.extension.toTrafficString
import com.v2ray.ang.handler.FaviconStore
import com.v2ray.ang.ui.mobile.compose.PixelPanel
import com.v2ray.ang.ui.mobile.compose.PixelUnit
import com.v2ray.ang.util.Utils
import java.text.DateFormat
import java.util.Date

/** The site's own icon, or the pixel cat while there is none. */
@Composable
fun SiteIcon(host: String, tint: Color, size: Dp, modifier: Modifier = Modifier) {
    val icons by FaviconStore.icons.collectAsStateWithLifecycle()
    val icon = icons[host]
    if (icon != null) {
        Image(
            bitmap = icon,
            contentDescription = null,
            contentScale = ContentScale.Fit,
            filterQuality = FilterQuality.Medium,
            modifier = modifier.size(size)
        )
    } else {
        androidx.compose.foundation.Image(painterResource(R.drawable.neko_logo), contentDescription = null, modifier = modifier.size(size))
    }
}

/**
 * Website of the subscription whose tab is selected. See-through white with a
 * gold frame in both themes, so that it cannot be taken for one more server.
 */
@Composable
fun SubscriptionInfoPanel(info: SubscriptionSummary, /** The list that scrolls below it. */ behind: GraphicsLayer? = null, modifier: Modifier = Modifier) {
    PixelPanel(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 4.dp)
            .frosted(LocalPictureLayer.current, behind),
        // Without the blur the rows below would mix with the text.
        color = Color.White.copy(alpha = if (canBlur) 0.72f else 0.93f),
        borderColor = Gold,
        solid = true,
        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 8.dp)
    ) {
        AnimatedContent(
            targetState = info,
            transitionSpec = { (fadeIn(tween(180)) + slideInVertically { it / 4 }) togetherWith fadeOut(tween(90)) },
            label = "subscription"
        ) { shown ->
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                WebsiteRow(shown)
            }
        }
    }
}

private val Gold = Color(0xFF7CC4FF)

// The panel stays light in the dark theme too, so its text has colours of its own.
private val Label = Color(0xFF0B4F94)
private val Soft = Color(0xFF52405E)
private val Link = Color(0xFF0B4F94)

@Composable
private fun WebsiteRow(info: SubscriptionSummary) {
    val context = LocalContext.current
    val open = info.websiteUrl
    Row(
        modifier = if (open != null) Modifier.clickable { Utils.openUri(context, open) } else Modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Icon(painterResource(R.drawable.ic_globe_24dp), stringResource(R.string.sub_panel_website), Modifier.size(20.dp), tint = Label)
        Text(
            info.website.ifEmpty { "—" },
            style = MaterialTheme.typography.bodyMedium,
            color = if (open != null) Link else Soft,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}
