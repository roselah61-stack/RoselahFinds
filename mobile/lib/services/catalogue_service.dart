import '../core/network/api_client.dart';
import '../models/catalogue.dart';
import '../models/json.dart';
import '../models/shopping.dart';

class CatalogueService {
  CatalogueService(this._api);
  final ApiClient _api;

  Future<HomeFeed> home() async => HomeFeed.fromJson(((await _api.get('/home'))['data'] as Map).cast());

  Future<StoreSettings> settings() async => StoreSettings.fromJson(((await _api.get('/settings'))['data'] as Map).cast());

  Future<List<Category>> categories() async => listOf((await _api.get('/categories'))['data'], Category.fromJson);

  Future<List<ProductCollection>> collections() async =>
      listOf((await _api.get('/collections', query: {'per_page': 50}))['data'], ProductCollection.fromJson);

  Future<ProductCollection> collection(String slug) async => ProductCollection.fromJson(((await _api.get('/collections/$slug'))['data'] as Map).cast());

  Future<Paginated<ProductSummary>> products(ProductQuery q, {int page = 1}) async =>
      Paginated.fromJson(((await _api.get('/products', query: q.toQuery(page))) as Map).cast(), ProductSummary.fromJson);

  Future<ProductDetail> product(String slug) async {
    final res = (await _api.get('/products/$slug') as Map).cast<String, dynamic>();
    return ProductDetail.fromJson((res['data'] as Map).cast(), related: res['related'] as List?);
  }

  Future<List<DeliveryZone>> deliveryZones() async => listOf((await _api.get('/delivery-zones'))['data'], DeliveryZone.fromJson);
}
