{{flutter_js}}
{{flutter_build_config}}

// Serve CanvasKit from the bundle rather than Google's CDN so the app boots
// on hosts that cannot reach gstatic.org (and works fully offline).
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: "canvaskit/",
  },
});
