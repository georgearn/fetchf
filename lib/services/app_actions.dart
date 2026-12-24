/// The buttons beside a run of downloads in the system's own progress.
///
/// FetchF keeps only what the download queue uses from Mornye's app actions:
/// the queue registers [AppActionService.onDownloads], and nothing on the
/// native side sends app actions here, so it is never called.
enum DownloadControl {
  pause,
  resume,
  cancel;

  static DownloadControl? parse(Object? id) {
    for (final control in values) {
      if (control.name == id) return control;
    }
    return null;
  }
}

class AppActionService {
  AppActionService._();

  static final instance = AppActionService._();

  /// Set by the download queue; answers whether there was a run to control.
  bool Function(DownloadControl control)? onDownloads;
}
