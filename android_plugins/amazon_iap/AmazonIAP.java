package com.bqsquad.amazoniap;

// BQ SQWAD — Amazon Appstore In-App Purchasing for Godot 4 (v2 Android plugin).
// The Amazon release workflow copies this file into android/build/src/com/bqsquad/amazoniap/ and the
// addons/bq_amazon_iap export plugin adds the SDK dependency + the plugin meta-data to the manifest.
// GDScript: Engine.get_singleton("AmazonIAP") -> init(), getProductData(skus), purchase(sku),
// getPurchaseUpdates(reset), notifyFulfillment(receiptId). Results arrive as JSON-string signals.

import android.app.Activity;
import android.util.Log;

import androidx.annotation.NonNull;

import com.amazon.device.iap.PurchasingListener;
import com.amazon.device.iap.PurchasingService;
import com.amazon.device.iap.model.FulfillmentResult;
import com.amazon.device.iap.model.Product;
import com.amazon.device.iap.model.ProductDataResponse;
import com.amazon.device.iap.model.PurchaseResponse;
import com.amazon.device.iap.model.PurchaseUpdatesResponse;
import com.amazon.device.iap.model.Receipt;
import com.amazon.device.iap.model.UserDataResponse;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

public class AmazonIAP extends GodotPlugin implements PurchasingListener {
    private static final String TAG = "BQAmazonIAP";
    private boolean registered = false;

    public AmazonIAP(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "AmazonIAP";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("user_data", String.class));
        s.add(new SignalInfo("product_data", String.class));
        s.add(new SignalInfo("purchase_response", String.class));
        s.add(new SignalInfo("purchase_updates", String.class));
        return s;
    }

    @UsedByGodot
    public void init() {
        final Activity a = getActivity();
        if (a == null || registered) return;
        a.runOnUiThread(() -> {
            try {
                PurchasingService.registerListener(a.getApplicationContext(), this);
                registered = true;
                PurchasingService.getUserData();
                PurchasingService.getPurchaseUpdates(false);
            } catch (Throwable t) {
                Log.e(TAG, "register failed", t);
            }
        });
    }

    @UsedByGodot
    public boolean isReady() {
        return registered;
    }

    @UsedByGodot
    public void getProductData(String[] skus) {
        if (!registered) return;
        PurchasingService.getProductData(new HashSet<>(Arrays.asList(skus)));
    }

    @UsedByGodot
    public String purchase(String sku) {
        if (!registered) return "";
        return PurchasingService.purchase(sku).toString();
    }

    @UsedByGodot
    public void getPurchaseUpdates(boolean reset) {
        if (!registered) return;
        PurchasingService.getPurchaseUpdates(reset);
    }

    @UsedByGodot
    public void notifyFulfillment(String receiptId) {
        if (!registered) return;
        PurchasingService.notifyFulfillment(receiptId, FulfillmentResult.FULFILLED);
    }

    @Override
    public void onMainResume() {
        if (registered) PurchasingService.getPurchaseUpdates(false);
    }

    private static JSONObject receiptJson(Receipt r) throws JSONException {
        JSONObject o = new JSONObject();
        o.put("receipt_id", r.getReceiptId());
        o.put("sku", r.getSku());
        o.put("canceled", r.isCanceled());
        o.put("type", String.valueOf(r.getProductType()));
        return o;
    }

    @Override
    public void onUserDataResponse(UserDataResponse resp) {
        try {
            JSONObject o = new JSONObject();
            o.put("status", String.valueOf(resp.getRequestStatus()));
            if (resp.getUserData() != null) {
                o.put("user_id", resp.getUserData().getUserId());
                o.put("marketplace", resp.getUserData().getMarketplace());
            }
            emitSignal("user_data", o.toString());
        } catch (JSONException e) { Log.e(TAG, "user json", e); }
    }

    @Override
    public void onProductDataResponse(ProductDataResponse resp) {
        try {
            JSONObject o = new JSONObject();
            o.put("status", String.valueOf(resp.getRequestStatus()));
            JSONObject prices = new JSONObject();
            Map<String, Product> m = resp.getProductData();
            if (m != null) {
                for (Map.Entry<String, Product> e : m.entrySet()) {
                    prices.put(e.getKey(), e.getValue().getPrice());
                }
            }
            o.put("prices", prices);
            JSONArray un = new JSONArray();
            if (resp.getUnavailableSkus() != null) for (String s : resp.getUnavailableSkus()) un.put(s);
            o.put("unavailable", un);
            emitSignal("product_data", o.toString());
        } catch (JSONException e) { Log.e(TAG, "product json", e); }
    }

    @Override
    public void onPurchaseResponse(PurchaseResponse resp) {
        try {
            JSONObject o = new JSONObject();
            o.put("status", String.valueOf(resp.getRequestStatus()));
            o.put("request_id", String.valueOf(resp.getRequestId()));
            if (resp.getReceipt() != null) o.put("receipt", receiptJson(resp.getReceipt()));
            emitSignal("purchase_response", o.toString());
        } catch (JSONException e) { Log.e(TAG, "purchase json", e); }
    }

    @Override
    public void onPurchaseUpdatesResponse(PurchaseUpdatesResponse resp) {
        try {
            JSONObject o = new JSONObject();
            o.put("status", String.valueOf(resp.getRequestStatus()));
            JSONArray arr = new JSONArray();
            if (resp.getReceipts() != null) for (Receipt r : resp.getReceipts()) arr.put(receiptJson(r));
            o.put("receipts", arr);
            o.put("has_more", resp.hasMore());
            emitSignal("purchase_updates", o.toString());
            if (resp.hasMore()) PurchasingService.getPurchaseUpdates(false);
        } catch (JSONException e) { Log.e(TAG, "updates json", e); }
    }
}
