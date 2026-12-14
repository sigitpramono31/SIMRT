package com.rs.simrt.config;

import com.rs.simrt.service.SimrtRoomStore;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import javax.servlet.ServletContextEvent;
import javax.servlet.ServletContextListener;

public class BookingHistoryRetentionListener implements ServletContextListener {
    private ScheduledExecutorService backgroundExecutor;

    @Override
    public void contextInitialized(ServletContextEvent event) {
        backgroundExecutor = Executors.newScheduledThreadPool(2, task -> {
            Thread thread = new Thread(task, "simrt-booking-background");
            thread.setDaemon(true);
            return thread;
        });
        backgroundExecutor.scheduleWithFixedDelay(
            () -> {
                try {
                    SimrtRoomStore.getInstance().maintainBookingHistoryRetention();
                } catch (RuntimeException e) {
                    event.getServletContext().log("Booking history retention failed.", e);
                }
            },
            0, 24, TimeUnit.HOURS
        );
        backgroundExecutor.scheduleWithFixedDelay(
            () -> {
                try {
                    SimrtRoomStore.getInstance().syncExpiredBookings();
                } catch (Exception e) {
                    e.printStackTrace();
                }
            },
            0, 15, TimeUnit.SECONDS
        );
    }

    @Override
    public void contextDestroyed(ServletContextEvent event) {
        if (backgroundExecutor != null) backgroundExecutor.shutdownNow();
    }
}
