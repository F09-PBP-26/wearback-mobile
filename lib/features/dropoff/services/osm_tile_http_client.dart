import 'package:http/http.dart' as http;
import 'package:wearback_mobile/features/dropoff/services/osm_tile_http_client_stub.dart'
    if (dart.library.js_interop) 'package:wearback_mobile/features/dropoff/services/osm_tile_http_client_web.dart'
    as platform;

http.Client createOsmTileHttpClient() => platform.createOsmTileHttpClient();
