package com.v2ray.ang.ui.mobile.compose

/** A 32-bit process, taken to be a weak phone: the costly effects are left out there. */
val lowEnd: Boolean by lazy { !android.os.Process.is64Bit() }
