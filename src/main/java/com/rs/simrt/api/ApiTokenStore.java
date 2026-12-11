package com.rs.simrt.api;

import com.rs.simrt.model.UserItem;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

public final class ApiTokenStore {
    private static final long TOKEN_LIFETIME_MILLIS = TimeUnit.HOURS.toMillis(12);
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final Map<String, TokenEntry> TOKENS = new ConcurrentHashMap<>();

    private ApiTokenStore() {
    }

    public static String issue(UserItem user) {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        TOKENS.put(token, new TokenEntry(user, System.currentTimeMillis() + TOKEN_LIFETIME_MILLIS));
        return token;
    }

    public static UserItem findUser(String token) {
        if (token == null || token.isEmpty()) return null;

        TokenEntry entry = TOKENS.get(token);
        if (entry == null) return null;
        if (entry.expiresAtMillis <= System.currentTimeMillis()) {
            TOKENS.remove(token, entry);
            return null;
        }
        return entry.user;
    }

    public static void revoke(String token) {
        if (token != null) TOKENS.remove(token);
    }

    private static final class TokenEntry {
        private final UserItem user;
        private final long expiresAtMillis;

        private TokenEntry(UserItem user, long expiresAtMillis) {
            this.user = user;
            this.expiresAtMillis = expiresAtMillis;
        }
    }
}
