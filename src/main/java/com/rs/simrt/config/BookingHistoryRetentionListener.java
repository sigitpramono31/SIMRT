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
        backgroundExecutor = Executors.newScheduledThreadPool(3, task -> {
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
                    event.getServletContext().log("Booking status synchronization failed.", e);
                }
            },
            0, 15, TimeUnit.SECONDS
        );
        backgroundExecutor.scheduleWithFixedDelay(
            () -> {
                try {
                    SimrtRoomStore.getInstance().createUpcomingBookingReminders(60);
                } catch (RuntimeException e) {
                    event.getServletContext().log("Upcoming booking reminders failed.", e);
                }
            },
            0, 1, TimeUnit.MINUTES
        );
    }

    @Override
    public void contextDestroyed(ServletContextEvent event) {
        if (backgroundExecutor != null) backgroundExecutor.shutdownNow();
    }
}
