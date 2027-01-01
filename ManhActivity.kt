package com.custom.myvpn.ui.manh

import android.content.*
import android.net.VpnService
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
import kotlinx.coroutines.delay
import androidx.core.content.ContextCompat
import com.custom.myvpn.AppConfig
import com.custom.myvpn.core.LauncherManager
import com.custom.myvpn.handler.MmkvManager
import com.custom.myvpn.helper.MessageHelper
import com.custom.myvpn.ui.logcat.LogcatActivity
import com.custom.myvpn.ui.main.MainActivity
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

    private fun open(c: Class<*>) = startActivity(Intent(this, c))

    private data class Tab(val icon: Int, val name: String)

    @Composable
    private fun App() {
        var tab by remember { mutableIntStateOf(0) }
        val tabs = listOf(
            Tab(R.drawable.ic_flash_on_24dp, "Trang chủ"), Tab(R.drawable.ic_subscriptions_24dp, "Máy chủ"),
            Tab(R.drawable.ic_logcat_24dp, "Thống kê"), Tab(R.drawable.ic_share_24dp, "Phát mạng"),
            Tab(R.drawable.ic_settings_24dp, "Tôi"))
        val bg = Brush.linearGradient(listOf(Color(0xFF12705A), Color(0xFF0B2A36), Color(0xFF101B33), Color(0xFF3F2F80)))
        Box(Modifier.fillMaxSize().background(bg).systemBarsPadding()) {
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
                        Icon(painterResource(t.icon), t.name, tint = c, modifier = Modifier.size(22.dp))
                        Text(t.name, color = c, fontSize = 10.sp, maxLines = 1)
                    }
                }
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
                Text("MANH", color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                Text("Bảo vệ kết nối", color = Dim, fontSize = 12.sp)
            }
        }
        Glass {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Badge(R.drawable.ic_lock_24dp, running)
                Column(Modifier.padding(start = 12.dp)) {
                    Big(if (running) "Đã kết nối" else "Chưa kết nối")
                    Text(if (running) "Lưu lượng đi qua máy chủ" else "Lưu lượng đang đi trực tiếp", color = Dim, fontSize = 13.sp)
                }
            }
            Row(Modifier.fillMaxWidth().padding(vertical = 18.dp), verticalAlignment = Alignment.CenterVertically) {
                Badge(R.drawable.ic_per_apps_24dp, running)
                Dashes(Modifier.weight(1f))
                Badge(R.drawable.ic_flash_on_24dp, running)
                Dashes(Modifier.weight(1f))
                Badge(R.drawable.ic_share_24dp, running)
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
            Text(if (running) "⏻  Ngắt kết nối" else "⏻  Kết nối", fontWeight = FontWeight.Bold, fontSize = 17.sp)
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
        Button(onClick = { open(MainActivity::class.java) }, modifier = Modifier.fillMaxWidth()) {
            Text("Thêm sub  •  Cập nhật  •  Đo ping")
        }
        list.filter { it.second.remarks.contains(query, ignoreCase = true) }.forEach { (id, p) ->
            Line(if (id == selected) R.drawable.ic_action_done else R.drawable.ic_flash_on_24dp,
                p.remarks, p.configType.name, id == selected) {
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
}
