#!/bin/bash
cd /workspaces/manh-moi/MANH_source/project || exit 1
cat > app/src/main/java/com/custom/myvpn/ui/manh/ManhActivity.kt <<'KOTLIN'
package com.custom.myvpn.ui.manh

import android.content.*
import android.net.VpnService
import android.net.Uri
import android.graphics.BitmapFactory
import androidx.activity.enableEdgeToEdge
import androidx.activity.SystemBarStyle
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.layout.ContentScale
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.*
import java.io.File
import com.custom.myvpn.dto.entities.SubscriptionItem
import com.custom.myvpn.handler.AngConfigManager
import com.custom.myvpn.handler.SpeedtestManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextOverflow
import android.net.TrafficStats
import com.custom.myvpn.R
import androidx.core.content.ContextCompat
import com.custom.myvpn.AppConfig
import com.custom.myvpn.core.LauncherManager
import com.custom.myvpn.handler.MmkvManager
import com.custom.myvpn.helper.MessageHelper
import com.custom.myvpn.ui.logcat.LogcatActivity
import com.custom.myvpn.ui.perappproxy.PerAppProxyActivity
import com.custom.myvpn.ui.routing.RoutingSettingActivity
import com.custom.myvpn.ui.settings.SettingsActivity

private val Mint = Color(0xFF34D9A0)
private val Dim = Color(0xFFB4C4CC)

class ManhActivity : ComponentActivity() {
    private var running by mutableStateOf(false)
    private var refresh by mutableIntStateOf(0)

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context?, i: Intent?) {
            when (i?.getIntExtra("key", 0)) {
                AppConfig.MSG_STATE_RUNNING, AppConfig.MSG_STATE_START_SUCCESS -> running = true
                AppConfig.MSG_STATE_NOT_RUNNING, AppConfig.MSG_STATE_START_FAILURE,
                AppConfig.MSG_STATE_STOP_SUCCESS -> running = false
            }
        }
    }
    private val permission = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        if (it.resultCode == RESULT_OK) LauncherManager.startService(this)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(SystemBarStyle.dark(0), SystemBarStyle.dark(0))
        loadWallpaper()
        ContextCompat.registerReceiver(this, receiver,
            IntentFilter(AppConfig.BROADCAST_ACTION_ACTIVITY), ContextCompat.RECEIVER_EXPORTED)
        setContent { MaterialTheme(darkColorScheme(primary = Mint)) { App() } }
    }

    override fun onResume() {
        super.onResume()
        refresh++
        MessageHelper.sendMsg2Service(application, AppConfig.MSG_REGISTER_CLIENT, "")
    }

    override fun onDestroy() {
        unregisterReceiver(receiver)
        super.onDestroy()
    }

    private fun toggle() {
        if (running) return LauncherManager.stopService(this).let {}
        val ask = VpnService.prepare(this)
        if (ask != null) permission.launch(ask) else LauncherManager.startService(this)
    }

    private var wallpaper by mutableStateOf<ImageBitmap?>(null)
    private var busy by mutableStateOf("")
    private val pings = mutableStateMapOf<String, Long>()

    private val picker = registerForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
        if (uri != null) {
            contentResolver.openInputStream(uri)?.use { i -> File(filesDir, "bg").outputStream().use { i.copyTo(it) } }
            loadWallpaper()
        }
    }

    private fun loadWallpaper() {
        val f = File(filesDir, "bg")
        val o = BitmapFactory.Options().apply { inSampleSize = if (f.length() > 1_500_000) 2 else 1 }
        wallpaper = if (f.exists()) BitmapFactory.decodeFile(f.path, o)?.asImageBitmap() else null
    }

    private fun work(label: String, job: () -> String) {
        if (busy.isNotEmpty()) return
        busy = label
        lifecycleScope.launch {
            val msg = withContext(Dispatchers.IO) { runCatching(job).getOrElse { "Lỗi: ${it.message}" } }
            busy = ""
            refresh++
            android.widget.Toast.makeText(this@ManhActivity, msg, android.widget.Toast.LENGTH_LONG).show()
        }
    }

    private fun updateSubs() = work("Đang cập nhật sub…") {
        val r = AngConfigManager.updateConfigViaSubAll()
        "Đã cập nhật, ${MmkvManager.decodeAllServerList().size} máy chủ" +
            if (MmkvManager.decodeAllServerList().isEmpty()) " (kiểm tra lại link)" else ""
    }

    private fun pingAll() = work("Đang đo ping…") {
        MmkvManager.decodeAllServerList().forEach { id ->
            val p = MmkvManager.decodeServerConfig(id) ?: return@forEach
            val port = p.serverPort?.toIntOrNull() ?: return@forEach
            pings[id] = SpeedtestManager.socketConnectTime(p.server.orEmpty(), port)
        }
        pings.filterValues { it > 0 }.minByOrNull { it.value }?.let { MmkvManager.setSelectServer(it.key) }
        "Đã đo xong, chọn máy chủ ping thấp nhất"
    }

    private fun open(c: Class<*>) = startActivity(Intent(this, c))

    private data class Tab(val icon: ImageVector, val name: String)

    private fun icon(d: String) = ImageVector.Builder("i", 24.dp, 24.dp, 24f, 24f)
        .addPath(addPathNodes(d), stroke = SolidColor(Color.White), strokeLineWidth = 1.8f,
            strokeLineCap = StrokeCap.Round, strokeLineJoin = StrokeJoin.Round).build()

    private val home = icon("M3 11L12 3L21 11M5 10V21H10V15H14V21H19V10")
    private val server = icon("M3 4H21V10H3ZM3 14H21V20H3ZM7 7H7.1M7 17H7.1")
    private val chart = icon("M5 20V12M12 20V4M19 20V9")
    private val wifi = icon("M3 9Q12 1 21 9M6 13Q12 8 18 13M9 17Q12 14 15 17M12 20H12.1")
    private val user = icon("M8 8A4 4 0 1 0 16 8A4 4 0 1 0 8 8M4 21C4 13 20 13 20 21")
    private val bolt = icon("M13 2L5 14H11L10 22L19 9H13Z")
    private val phone = icon("M7 2H17V22H7ZM11 18H13")
    private val globe = icon("M3 12A9 9 0 1 0 21 12A9 9 0 1 0 3 12M3 12H21M12 3Q4 12 12 21Q20 12 12 3")
    private val shield = icon("M12 3L20 6V12Q19 19 12 22Q5 19 4 12V6ZM9 12H15")

    @Composable
    private fun App() {
        var tab by remember { mutableIntStateOf(0) }
        val tabs = listOf(Tab(home, "Trang chủ"), Tab(server, "Máy chủ"), Tab(chart, "Thống kê"),
            Tab(wifi, "Phát mạng"), Tab(user, "Tôi"))
        val bg = Brush.linearGradient(listOf(Color(0xFF12705A), Color(0xFF0B2A36), Color(0xFF101B33), Color(0xFF3F2F80)))
        Box(Modifier.fillMaxSize().background(bg)) {
            wallpaper?.let {
                Image(it, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
                Box(Modifier.fillMaxSize().background(Color.Black.copy(.45f)))
            }
            Box(Modifier.fillMaxSize().systemBarsPadding()) {
            key(tab) {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                    .padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 100.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    when (tab) {
                        0 -> Home { tab = 1 }
                        1 -> Servers()
                        2 -> Stats()
                        3 -> {
                            Title("Phát mạng", "Chia sẻ kết nối cho thiết bị khác")
                            Line(R.drawable.ic_share_24dp, "Chia sẻ bằng proxy", "Bật trong cài đặt") { open(SettingsActivity::class.java) }
                            Line(R.drawable.ic_lock_24dp, "Điểm phát Wi-Fi", "Chưa hỗ trợ")
                        }
                        else -> {
                            Title("Cài đặt", "Tối ưu kết nối và tuỳ chọn nâng cao")
                            Toggle("Bật sniffing", AppConfig.PREF_SNIFFING_ENABLED, true)
                            Toggle("Hiện tốc độ trên thông báo", AppConfig.PREF_SPEED_ENABLED, false)
                            Toggle("Tự kết nối khi khởi động máy", AppConfig.PREF_IS_BOOTED, false)
                            Line(R.drawable.ic_image_24dp, "Chọn hình nền", "Lấy ảnh từ máy") { picker.launch("image/*") }
                            Line(R.drawable.ic_delete_24dp, "Dùng nền mặc định", "Bỏ ảnh đã chọn") {
                                File(filesDir, "bg").delete(); wallpaper = null
                            }
                            Line(R.drawable.ic_settings_24dp, "Cài đặt chung", "Tự động hoá, giao diện") { open(SettingsActivity::class.java) }
                            Line(R.drawable.ic_routing_24dp, "Định tuyến", "Luật GeoIP và GeoSite") { open(RoutingSettingActivity::class.java) }
                            Line(R.drawable.ic_per_apps_24dp, "Ứng dụng riêng", "Chọn app đi qua VPN") { open(PerAppProxyActivity::class.java) }
                            Line(R.drawable.ic_logcat_24dp, "Nhật ký", "Log của lõi Xray") { open(LogcatActivity::class.java) }
                        }
                    }
                }
            }
            Row(Modifier.align(Alignment.BottomCenter).padding(12.dp).fillMaxWidth().clip(CircleShape)
                .background(Color(0xF0283658)).border(1.dp, Color.White.copy(.18f), CircleShape).padding(6.dp)) {
                tabs.forEachIndexed { i, t ->
                    val c = if (tab == i) Mint else Dim
                    Column(Modifier.weight(1f).clip(CircleShape)
                        .background(if (tab == i) Mint.copy(.18f) else Color.Transparent)
                        .clickable { tab = i }.padding(vertical = 8.dp),
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        Icon(t.icon, t.name, tint = c, modifier = Modifier.size(22.dp))
                        Text(t.name, color = c, fontSize = 10.sp, maxLines = 1)
                    }
                }
            }
            if (busy.isNotEmpty()) Text(busy, color = Color.Black, modifier = Modifier.align(Alignment.TopCenter)
                .clip(CircleShape).background(Mint).padding(horizontal = 16.dp, vertical = 8.dp))
            }
        }
    }

    @Composable
    private fun Home(pick: () -> Unit) {
        val current = remember(refresh, running) {
            MmkvManager.getSelectServer()?.let { MmkvManager.decodeServerConfig(it)?.remarks }
        }
        var down by remember { mutableLongStateOf(0L) }
        var up by remember { mutableLongStateOf(0L) }
        LaunchedEffect(Unit) {
            var r = TrafficStats.getTotalRxBytes()
            var t = TrafficStats.getTotalTxBytes()
            while (true) {
                delay(1000)
                val nr = TrafficStats.getTotalRxBytes()
                val nt = TrafficStats.getTotalTxBytes()
                down = (nr - r) / 1024; up = (nt - t) / 1024
                r = nr; t = nt
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Badge(R.drawable.ic_flash_on_24dp, true)
            Column(Modifier.padding(start = 12.dp)) {
                Text("MVT", color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                Text("Bảo vệ kết nối", color = Dim, fontSize = 12.sp)
            }
        }
        Glass {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Badge(shield, running)
                Column(Modifier.padding(start = 12.dp)) {
                    Big(if (running) "Đã kết nối" else "Chưa kết nối")
                    Text(if (running) "Lưu lượng đi qua máy chủ" else "Lưu lượng đang đi trực tiếp", color = Dim, fontSize = 13.sp)
                }
            }
            Row(Modifier.fillMaxWidth().padding(vertical = 18.dp), verticalAlignment = Alignment.CenterVertically) {
                Badge(phone, running)
                Dashes(Modifier.weight(1f))
                Badge(bolt, running)
                Dashes(Modifier.weight(1f))
                Badge(globe, running)
            }
            Line(R.drawable.ic_flash_on_24dp, current ?: "Chưa chọn máy chủ", "Máy chủ hiện tại  ›", pick)
        }
        Glass {
            Row(Modifier.fillMaxWidth()) {
                Stat("↓ Xuống", "$down KB/s", Modifier.weight(1f))
                Stat("↑ Lên", "$up KB/s", Modifier.weight(1f))
            }
        }
        Button(onClick = ::toggle, modifier = Modifier.fillMaxWidth().height(60.dp),
            colors = ButtonDefaults.buttonColors(containerColor = if (running) Color(0xFFE5606A) else Mint,
                contentColor = Color(0xFF06261C))) {
            Text(if (running) "Ngắt kết nối" else "Kết nối", fontWeight = FontWeight.Bold, fontSize = 17.sp)
        }
    }

    @Composable
    private fun Servers() {
        var selected by remember(refresh) { mutableStateOf(MmkvManager.getSelectServer()) }
        var query by remember { mutableStateOf("") }
        val list = remember(refresh) {
            MmkvManager.decodeAllServerList().mapNotNull { id -> MmkvManager.decodeServerConfig(id)?.let { id to it } }
        }
        Title("Máy chủ", "${list.size} máy chủ")
        OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth(), shape = CircleShape, singleLine = true,
            placeholder = { Text("Tìm theo tên máy chủ", color = Dim) })
        var add by remember { mutableStateOf(false) }
        var url by remember { mutableStateOf("") }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button({ add = true }, Modifier.weight(1f)) { Text("+ Sub") }
            Button(::updateSubs, Modifier.weight(1f)) { Text("Cập nhật") }
            Button(::pingAll, Modifier.weight(1f)) { Text("Ping") }
        }
        if (add) AlertDialog(onDismissRequest = { add = false },
            title = { Text("Thêm sub hoặc cấu hình") },
            text = { OutlinedTextField(url, { url = it }, placeholder = { Text("Dán link https:// hoặc vless://…") }, maxLines = 4) },
            confirmButton = { TextButton({
                val t = url.trim()
                add = false; url = ""
                if (t.startsWith("http")) {
                    MmkvManager.encodeSubscription("", SubscriptionItem(remarks = "Sub", url = t))
                    updateSubs()
                } else if (t.isNotEmpty()) work("Đang nhập…") {
                    "Đã nhập ${AngConfigManager.importBatchConfig(t, "", true).first} máy chủ"
                }
            }) { Text("Thêm") } })
        list.filter { it.second.remarks.contains(query, ignoreCase = true) }.forEach { (id, p) ->
            Line(if (id == selected) R.drawable.ic_action_done else R.drawable.ic_flash_on_24dp,
                p.remarks, p.configType.name + (pings[id]?.let { if (it > 0) "  •  $it ms" else "  •  lỗi" } ?: ""), id == selected) {
                MmkvManager.setSelectServer(id)
                selected = id
                if (running) LauncherManager.restartService(this)
            }
        }
    }

    @Composable
    private fun Stats() {
        val rx = remember { TrafficStats.getUidRxBytes(applicationInfo.uid) / 1048576 }
        val tx = remember { TrafficStats.getUidTxBytes(applicationInfo.uid) / 1048576 }
        Title("Thống kê", "Lưu lượng của app từ khi khởi động máy")
        Glass {
            Text("Tổng lưu lượng", color = Dim)
            Big("${rx + tx} MB")
            Row(Modifier.fillMaxWidth().padding(top = 12.dp)) {
                Stat("Tải về", "$rx MB", Modifier.weight(1f))
                Stat("Tải lên", "$tx MB", Modifier.weight(1f))
            }
        }
    }

    @Composable
    private fun Badge(icon: Int, on: Boolean) =
        Box(Modifier.size(46.dp).clip(CircleShape).background(if (on) Mint.copy(.22f) else Color.White.copy(.1f))
            .border(1.dp, if (on) Mint else Color.White.copy(.25f), CircleShape), contentAlignment = Alignment.Center) {
            Icon(painterResource(icon), null, tint = if (on) Mint else Color.White, modifier = Modifier.size(22.dp))
        }

    @Composable
    private fun Dashes(m: Modifier) {
        val c = if (running) Mint else Dim
        Canvas(m.height(2.dp).padding(horizontal = 6.dp)) {
            drawLine(c, center.copy(x = 0f), center.copy(x = size.width), 3f,
                pathEffect = PathEffect.dashPathEffect(floatArrayOf(12f, 10f)))
        }
    }

    @Composable
    private fun Stat(a: String, b: String, m: Modifier) = Column(m, horizontalAlignment = Alignment.CenterHorizontally) {
        Text(a, color = Dim, fontSize = 12.sp)
        Text(b, color = Color.White, fontWeight = FontWeight.Bold)
    }

    @Composable
    private fun Title(a: String, b: String) = Column { Big(a); Text(b, color = Dim) }

    @Composable
    private fun Big(s: String) = Text(s, color = Color.White, fontSize = 26.sp, fontWeight = FontWeight.Bold)

    @Composable
    private fun Glass(onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
        val shape = RoundedCornerShape(22.dp)
        Column(Modifier.fillMaxWidth().clip(shape).background(Color.White.copy(.09f))
            .border(1.dp, Color.White.copy(.2f), shape)
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(16.dp), content = content)
    }

    @Composable
    private fun Line(icon: Int, a: String, b: String, onClick: (() -> Unit)? = null) =
        Line(icon, a, b, false, onClick)

    @Composable
    private fun Line(icon: Int, a: String, b: String, on: Boolean, onClick: (() -> Unit)?) = Glass(onClick) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Badge(icon, on)
            Column(Modifier.padding(start = 12.dp)) {
                Text(a, color = Color.White, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(b, color = Dim, fontSize = 12.sp)
            }
        }
    }

    @Composable
    private fun Badge(icon: ImageVector, on: Boolean) =
        Box(Modifier.size(46.dp).clip(CircleShape).background(if (on) Mint.copy(.22f) else Color.White.copy(.1f))
            .border(1.dp, if (on) Mint else Color.White.copy(.25f), CircleShape), contentAlignment = Alignment.Center) {
            Icon(icon, null, tint = if (on) Mint else Color.White, modifier = Modifier.size(22.dp))
        }

    @Composable
    private fun Toggle(label: String, pref: String, default: Boolean) = Glass {
        var on by remember { mutableStateOf(MmkvManager.decodeSettingsBool(pref, default)) }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(label, color = Color.White, modifier = Modifier.weight(1f))
            Switch(on, { on = it; MmkvManager.encodeSettings(pref, it) })
        }
    }
}
KOTLIN
sed -i 's|\(name="app_name"[^>]*>\)[^<]*<|\1MVT<|' app/src/main/res/values*/strings.xml
OUT=/workspaces/manh-v2ray
rm -f $OUT/MVT.apk
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
if [ "$(swapon --noheadings | wc -l)" = 0 ]; then sudo fallocate -l 6G /tmp/swap && sudo chmod 600 /tmp/swap && sudo mkswap /tmp/swap && sudo swapon /tmp/swap; fi
if ./gradlew assembleFdroidDebug --no-daemon --max-workers=1 -Dorg.gradle.jvmargs="-Xmx2g -XX:MaxMetaspaceSize=768m" -Pkotlin.compiler.execution.strategy=in-process > $OUT/build.log 2>&1; then
  cp app/build/outputs/apk/fdroid/debug/*armeabi-v7a*.apk $OUT/MVT.apk && echo "===== XONG: MVT.apk ====="
else
  echo "===== LOI ====="; grep -A4 -E "went wrong|^e: " $OUT/build.log | cut -c1-200 | head -20
fi
