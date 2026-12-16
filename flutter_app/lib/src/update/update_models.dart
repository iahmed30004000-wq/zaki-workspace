/// WHAT THE APP KNOWS ABOUT A NEWER VERSION. The release workflow publishes `latest.json` beside the signed files on the GitHub release `flutter-latest`
/// (`scripts/make-update-manifest.mjs`): the build number, and for each app flavour the file, its SHA-256 and its size. Nothing else is read from it, and
/// anything that does not look exactly right is ignored (the app never offers a file it cannot check).
class UpdateOffer {
  const UpdateOffer({required this.build, required this.name, required this.file, required this.sha256, required this.size, required this.url});

  /// The Android versionCode: the app offers the update when this is greater than its own.
  final int build;
  final String name;
  final String file;
  final String sha256;
  final int size;
  final Uri url;
}

/// A file may be this big at most (a runaway or hostile answer must not fill the phone).
const int maxUpdateBytes = 300 * 1024 * 1024;

final RegExp _fileName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,79}\.apk$');
final RegExp _installerName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,79}\.exe$');
final RegExp _hash = RegExp(r'^[0-9a-f]{64}$');
final RegExp _version = RegExp(r'^\d+\.\d+\.\d+$');
final RegExp _tag = RegExp(r'^[A-Za-z0-9._-]{1,60}$');

/// The offer for [flavor] (`prod` or `next`; the Windows installer when [windows]) from the manifest, found on [feed] (the release's download address, without a trailing slash); null when the
/// manifest is not one this app understands or holds no file for the flavour.
UpdateOffer? offerOf(Object? json, {required String flavor, required String feed, bool windows = false}) {
  if (json is! Map<String, dynamic> || json['schema'] != 1) return null;
  final build = json['build'];
  final name = json['name'];
  final tag = json['tag'];
  final android = json['android'];
  if (build is! int || build < 1 || name is! String || !_version.hasMatch(name) || tag is! String || !_tag.hasMatch(tag) || android is! Map<String, dynamic>) return null;
  // Windows has one installer for the program (published only when it is signed); the phone has a file for each app
  final entry = windows ? json['windows'] : android[flavor];
  if (entry is! Map<String, dynamic>) return null;
  final file = entry['file'];
  final sha = entry['sha256'];
  final size = entry['size'];
  if (file is! String || !(windows ? _installerName : _fileName).hasMatch(file) || sha is! String || !_hash.hasMatch(sha) || size is! int || size < 1 || size > maxUpdateBytes) return null;
  final base = Uri.tryParse(feed);
  if (base == null || base.scheme != 'https' || base.host.isEmpty) return null;
  // the file sits beside the manifest on the same release, never at an address the manifest chose
  return UpdateOffer(build: build, name: name, file: file, sha256: sha, size: size, url: Uri.parse('$feed/$file'));
}

/// Redirects are followed by hand, so a hop to plain http or to a host that is not GitHub's is never followed.
const int updateMaxRedirects = 5;
const Duration updateDownloadBudget = Duration(minutes: 15);

bool updateHostAllowed(Uri u) {
  if (u.scheme != 'https') return false;
  final h = u.host.toLowerCase();
  return h == 'github.com' || h == 'githubusercontent.com' || h.endsWith('.githubusercontent.com');
}

/// Where a redirect from [from] with this `Location` goes; null when it has none or the place is not allowed.
Uri? redirectTarget(Uri from, String? location) {
  if (location == null || location.isEmpty) return null;
  final to = from.resolve(location);
  return updateHostAllowed(to) ? to : null;
}
