package com.rs.simrt.config;

import com.rs.simrt.service.SimrtRoomStore;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import javax.servlet.ServletContextEvent;
import javax.servlet.ServletContextListener;

public class BookingHistoryRetentionListener implements ServletContextListener {
    private ScheduledExecutorService cleanupExecutor;

    @Override
    public void contextInitialized(ServletContextEvent event) {
        cleanupExecutor = Executors.newSingleThreadScheduledExecutor(task -> {
            Thread thread = new Thread(task, "simrt-booking-history-retention");
            thread.setDaemon(true);
            return thread;
        });
        cleanupExecutor.scheduleWithFixedDelay(
            () -> SimrtRoomStore.getInstance().purgeExpiredBookingHistory(),
            0, 24, TimeUnit.HOURS
        );
    }

    @Override
    public void contextDestroyed(ServletContextEvent event) {
        if (cleanupExecutor != null) cleanupExecutor.shutdownNow();
    }
}
