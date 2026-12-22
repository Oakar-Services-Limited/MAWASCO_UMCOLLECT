// ignore_for_file: file_names
import 'dart:convert';

import 'package:http/http.dart' as http;

String getUrl() {
  // return "http://192.168.1.121:3003/api/";
  // return "http://192.168.1.136:3003/api/";
  return "https://api-utilitymanager.mawasco.co.ke/api/";
}

Map<String, dynamic> parseJwt(String token) {
  final parts = token.split('.');
  if (parts.length != 3) {
    return <String, dynamic>{"error": "Invalid token"};
  }

  final payload = _decodeBase64(parts[1]);
  final payloadMap = json.decode(payload);
  if (payloadMap is! Map<String, dynamic>) {
    return <String, dynamic>{"error": "Invalid token"};
  }

  return payloadMap;
}

/// User-facing copy when offline sync needs a fresh staff login.
const String kSessionExpiredSyncMessage =
    'Your token has expired. Log in again to sync.';

/// True when token is missing, malformed, or past JWT `exp`.
bool isJwtExpiredOrInvalid(String? token) {
  if (token == null || token.trim().isEmpty) return true;
  final decoded = parseJwt(token);
  if (decoded['error'] != null) return true;
  final exp = decoded['exp'];
  if (exp is! num) return false;
  final expiry =
      DateTime.fromMillisecondsSinceEpoch((exp * 1000).round(), isUtc: true);
  return DateTime.now().toUtc().isAfter(expiry);
}

bool responseIndicatesInvalidToken(int statusCode, String body) {
  if (statusCode == 401) return true;
  if (statusCode != 400) return false;
  try {
    final data = json.decode(body);
    if (data is Map) {
      final err = (data['error'] ?? data['message'] ?? '').toString().toLowerCase();
      return err.contains('invalid token') ||
          err.contains('jwt expired') ||
          err.contains('token expired') ||
          err.contains('jwt malformed');
    }
  } catch (_) {}
  return false;
}

/// Staff display name from JWT payload (login token includes `name` when issued by admin/login).
String staffDisplayNameFromJwt(Map<String, dynamic> decoded) {
  if (decoded['error'] != null) return '';
  return (decoded['name'] ??
          decoded['Name'] ??
          decoded['fullName'] ??
          decoded['FullName'] ??
          '')
      .toString()
      .trim();
}

String _decodeBase64(String str) {
  String output = str.replaceAll('-', '+').replaceAll('_', '/');

  switch (output.length % 4) {
    case 0:
      break;
    case 2:
      output += '==';
      break;
    case 3:
      output += '=';
      break;
    default:
      throw Exception('Illegal base64url string!"');
  }

  return utf8.decode(base64Url.decode(output));
}

List<String> getDMAs() {
  return [
    "Blue Valley",
    "Cheru Rititi",
    "Enea Sacco",
    "Factory Line",
    "Gathagana",
    "Gathehu",
    "Gathugu",
    "Gathumbi",
    "Gatina",
    "Gaturiri",
    "Giakairu",
    "Giakimuru",
    "Gichoru",
    "Gikore",
    "Gikumbo",
    "Githaiti",
    "Githambiro",
    "Gitugu",
    "Gitumbi",
    "Ihwagi",
    "Ikonju",
    "Indian",
    "Industry",
    "Itoga",
    "Jamaica",
    "Jambo",
    "Kahutini",
    "Kaiyaba",
    "Kangongoro",
    "Kanjuri",
    "Kanyama",
    "Karembu",
    "Karindundu",
    "Karogoto",
    "Karumaruma",
    "Kiaihuru",
    "Kiamabara",
    "Kiamariga Lower",
    "Kiamariaga Upper and lower",
    "Kiamucheru",
    "Kiamuthumbi",
    "Kiangai",
    "Kianjogu",
    "Kiangi",
    "Kihayu",
    "Kimathi",
    "Kindara A",
    "Kindara B",
    "King'ukiro",
    "Kiriko",
    "Kirima",
    "Kirimara Secondary",
    "Magutu",
    "Mathaithi A",
    "Mathaithi B",
    "Mbari Njora",
    "Mbari ya Kaigi",
    "Mbari ya Kanja",
    "Mbari ya Miiria",
    "Mbogoini B",
    "Migingo",
    "Muchoi",
    "Mugugutu",
    "Mukangu",
    "Muthua",
    "Mutiini",
    "N/A",
    "Ndiriti",
    "Ngorano-Hiriga DMA",
    "Ngurumo",
    "Ragati",
    "Rititi",
    "Rugoka",
    "Ruthagati",
    "Saigon",
    "Sofia",
    "Waweru",
  ];
}

List<String> getZones() {
  return [
    "--Select--",
    "Giakairu",
    "001 Gathugu",
    "002 Urban Institution",
    "003 Indian",
    "004 Industrial",
    "005 Karindundu",
    "006 Mathaithi",
    "007 Ragati",
    "008 Saigon 1",
    "009 Sofia",
    "010 Muthua",
    "011 Blue Valley",
    "012 83",
    "013 84",
    "014 85",
    "015 86",
    "016 87",
    "017 88",
    "018 Jambo-88",
    "019 Tumutumu-87",
    "019 89",
    "020 90",
    "021 91",
    "022 92",
    "023 82(Inst.Rural)",
    "024 93"
  ];
}

// --- Master meters catalog (name + dma + zone), cached for dropdown ---

class MasterMeterEntry {
  final String name;
  final String dma;
  final String zone;

  const MasterMeterEntry({
    required this.name,
    this.dma = '',
    this.zone = '',
  });
}

List<MasterMeterEntry> _masterMeterCatalogCache = [];
DateTime? _masterMeterNamesCacheTime;
Future<List<MasterMeterEntry>>? _masterMeterNamesFetchFuture;
const int _masterMeterNamesCacheMaxAgeSeconds = 300;

List<MasterMeterEntry>? getMasterMeterCatalogCached() {
  if (_masterMeterCatalogCache.isEmpty || _masterMeterNamesCacheTime == null) {
    return null;
  }
  final now = DateTime.now();
  if (now.difference(_masterMeterNamesCacheTime!).inSeconds >=
      _masterMeterNamesCacheMaxAgeSeconds) {
    return null;
  }
  return List.from(_masterMeterCatalogCache);
}

/// If cache is valid, returns names only; otherwise null.
List<String>? getMasterMeterNamesCached() {
  final catalog = getMasterMeterCatalogCached();
  if (catalog == null) return null;
  return catalog.map((e) => e.name).toList();
}

MasterMeterEntry? lookupMasterMeterByName(String name) {
  final key = name.trim();
  if (key.isEmpty || key == '--Select--') return null;
  for (final e in _masterMeterCatalogCache) {
    if (e.name == key) return e;
  }
  return null;
}

Future<List<MasterMeterEntry>> getMasterMeterCatalog() async {
  final cached = getMasterMeterCatalogCached();
  if (cached != null) return cached;

  if (_masterMeterNamesFetchFuture != null) {
    return _masterMeterNamesFetchFuture!;
  }

  _masterMeterNamesFetchFuture = _fetchMasterMeterCatalogFromApi();
  try {
    return await _masterMeterNamesFetchFuture!;
  } finally {
    _masterMeterNamesFetchFuture = null;
  }
}

/// Returns master meter names (cached if valid, otherwise fetches and caches).
Future<List<String>> getMasterMeterNames() async {
  final catalog = await getMasterMeterCatalog();
  return catalog.map((e) => e.name).toList();
}

Future<List<MasterMeterEntry>> _fetchMasterMeterCatalogFromApi() async {
  http.Response response;
  try {
    response = await http.get(
      Uri.parse("${getUrl()}wt/master-meters?limit=1000&namesOnly=1"),
      headers: <String, String>{
        'Content-Type': 'application/json; charset=UTF-8',
      },
    );
  } catch (e) {
    return List.from(_masterMeterCatalogCache);
  }

  if (response.statusCode != 200) {
    return List.from(_masterMeterCatalogCache);
  }

  final decoded = jsonDecode(response.body);
  final data = decoded['data'] as List? ?? [];
  final catalog = <MasterMeterEntry>[];
  final seen = <String>{};
  for (var meter in data) {
    if (meter['name'] == null || meter['name'].toString().isEmpty) continue;
    final name = meter['name'].toString().trim();
    if (name.isEmpty || seen.contains(name)) continue;
    seen.add(name);
    catalog.add(
      MasterMeterEntry(
        name: name,
        dma: meter['dma']?.toString().trim() ?? '',
        zone: meter['zone']?.toString().trim() ?? '',
      ),
    );
  }
  _masterMeterCatalogCache = catalog;
  _masterMeterNamesCacheTime = DateTime.now();
  return List.from(catalog);
}

/// Call from Home (or after login) to warm the cache so Master Meter Readings opens with list ready.
void preloadMasterMeterNames() {
  getMasterMeterNames();
}

/// Invalidate cache so next fetch gets fresh data. Call after creating/updating/deleting a master meter.
void invalidateMasterMeterNamesCache() {
  _masterMeterCatalogCache = [];
  _masterMeterNamesCacheTime = null;
  _masterMeterNamesFetchFuture = null;
}

/// Force refresh cache in background. Returns the fresh list when done.
Future<List<String>> refreshMasterMeterNamesCache() async {
  invalidateMasterMeterNamesCache();
  return getMasterMeterNames();
}
