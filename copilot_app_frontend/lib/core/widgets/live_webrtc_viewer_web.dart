// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// Embeds the backend WebRTC viewer page without changing dashboard styling.
class LiveWebRtcViewer extends StatefulWidget {
  final String roomId;

  const LiveWebRtcViewer({super.key, this.roomId = 'default'});

  @override
  State<LiveWebRtcViewer> createState() => _LiveWebRtcViewerState();
}

class _LiveWebRtcViewerState extends State<LiveWebRtcViewer> {
  static int _viewCounter = 0;
  late final String _viewType;
  late final html.IFrameElement _iframe;

  @override
  void initState() {
    super.initState();
    _viewType = 'live-webrtc-${_viewCounter++}';
    _registerIframe();
  }

  String get _apiOrigin {
    final url = AppConfig.apiBaseUrl;
    if (url.endsWith('/api')) {
      return url.substring(0, url.length - 4);
    }
    return url;
  }

  void _registerIframe() {
    final src =
        '$_apiOrigin/static/stream-viewer.html?room=${Uri.encodeComponent(widget.roomId)}&api=${Uri.encodeComponent(_apiOrigin)}';
    _iframe = html.IFrameElement()
      ..src = src
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..allow = 'camera; microphone; autoplay; encrypted-media';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (_) => _iframe);
  }

  @override
  void dispose() {
    _iframe.src = 'about:blank';
    _iframe.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: Colors.black,
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
