package com.clinicbook;

import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.sql.*;
import java.util.*;

final class Database implements AutoCloseable {
    @FunctionalInterface
    interface Work<T> {
        T run(Connection connection) throws SQLException;
    }

    private final HikariDataSource pool;

    Database(String url, String username, String password) {
        HikariConfig config = new HikariConfig();
        config.setJdbcUrl(url);
        config.setUsername(username);
        config.setPassword(password);
        config.setMaximumPoolSize(16);
        config.setMinimumIdle(4);
        config.setConnectionTimeout(5000);
        config.setIdleTimeout(300_000);
        config.setMaxLifetime(1_200_000);
        config.setPoolName("ClinicBookPool");
        config.addDataSourceProperty("connectTimeout", "5000");
        config.addDataSourceProperty("socketTimeout", "10000");
        config.addDataSourceProperty("cachePrepStmts", "true");
        config.addDataSourceProperty("prepStmtCacheSize", "250");
        config.addDataSourceProperty("prepStmtCacheSqlLimit", "2048");
        config.setConnectionInitSql("SET SESSION time_zone = '+07:00', SESSION innodb_lock_wait_timeout = 5");
        this.pool = new HikariDataSource(config);
    }

    void verify() throws SQLException {
        read(c -> one(c, "SELECT id FROM users LIMIT 1"));
    }

    long pingMs() throws SQLException {
        long t0 = System.nanoTime();
        read(c -> one(c, "SELECT 1 AS ok"));
        return Math.max(1, (System.nanoTime() - t0) / 1_000_000L);
    }

    <T> T read(Work<T> work) throws SQLException {
        return use(work, false);
    }

    <T> T transaction(Work<T> work) throws SQLException {
        return use(work, true);
    }

    private <T> T use(Work<T> work, boolean transaction) throws SQLException {
        try (Connection c = pool.getConnection()) {
            if (!transaction) {
                if (!c.getAutoCommit()) c.setAutoCommit(true);
                return work.run(c);
            }
            c.setTransactionIsolation(Connection.TRANSACTION_READ_COMMITTED);
            c.setAutoCommit(false);
            try {
                T result = work.run(c);
                c.commit();
                return result;
            } catch (SQLException | RuntimeException ex) {
                try { c.rollback(); } catch (SQLException rollback) { ex.addSuppressed(rollback); }
                throw ex;
            } finally {
                try { c.setAutoCommit(true); } catch (SQLException ignored) {}
            }
        }
    }

    static List<Map<String, Object>> rows(Connection c, String sql, Object... args) throws SQLException {
        try (PreparedStatement s = c.prepareStatement(sql)) {
            bind(s, args);
            try (ResultSet rs = s.executeQuery()) {
                var result = new ArrayList<Map<String, Object>>();
                ResultSetMetaData fields = rs.getMetaData();
                while (rs.next()) {
                    Map<String, Object> row = new LinkedHashMap<>();
                    for (int i = 1; i <= fields.getColumnCount(); i++) {
                        Object value = switch (fields.getColumnType(i)) {
                            case Types.DATE, Types.TIME, Types.TIMESTAMP -> rs.getString(i);
                            default -> rs.getObject(i);
                        };
                        row.put(fields.getColumnLabel(i), value);
                    }
                    result.add(row);
                }
                return result;
            }
        }
    }

    static Map<String, Object> one(Connection c, String sql, Object... args) throws SQLException {
        var result = rows(c, sql, args);
        return result.isEmpty() ? null : result.get(0);
    }

    static int update(Connection c, String sql, Object... args) throws SQLException {
        try (PreparedStatement s = c.prepareStatement(sql)) {
            bind(s, args);
            return s.executeUpdate();
        }
    }

    static long insert(Connection c, String sql, Object... args) throws SQLException {
        try (PreparedStatement s = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            bind(s, args);
            s.executeUpdate();
            try (ResultSet keys = s.getGeneratedKeys()) {
                if (!keys.next()) throw new SQLException("Missing generated key");
                return keys.getLong(1);
            }
        }
    }

    private static void bind(PreparedStatement statement, Object... args) throws SQLException {
        for (int i = 0; i < args.length; i++) statement.setObject(i + 1, args[i]);
    }

    @Override
    public void close() {
        pool.close();
    }
}
