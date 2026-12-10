package com.rs.simrt.vm;

import com.rs.simrt.model.UserItem;
import com.rs.simrt.service.SimrtRoomStore;
import java.io.Serializable;
import org.zkoss.bind.annotation.Command;
import org.zkoss.bind.annotation.Init;
import org.zkoss.bind.annotation.NotifyChange;
import org.zkoss.zk.ui.Executions;
import org.zkoss.zk.ui.Session;
import org.zkoss.zk.ui.Sessions;

public class LoginViewModel implements Serializable {

    private String username;
    private String password;
    private String errorMessage;
    private boolean hasError = false;
    private boolean showPassword = false;

    @Init
    public void init() {
        Session sess = Sessions.getCurrent();
        if (sess.getAttribute("userNip") != null && sess.getAttribute("userName") != null
                && sess.getAttribute("userRole") != null) {
            Executions.sendRedirect("/main.zul");
        }
    }

    @Command
    @NotifyChange({"showPassword", "passwordInputType"})
    public void toggleShowPassword() {
        this.showPassword = !this.showPassword;
    }

    @Command
    @NotifyChange({"hasError", "errorMessage"})
    public void doLogin() {
        this.hasError = false;
        this.errorMessage = "";

        if (username == null || username.trim().isEmpty() || password == null || password.trim().isEmpty()) {
            this.hasError = true;
            this.errorMessage = "NIP dan Password wajib diisi.";
            return;
        }

        UserItem user = SimrtRoomStore.getInstance().authenticate(username.trim(), password.trim());
        if (user == null) {
            this.hasError = true;
            this.errorMessage = "Akun tidak ditemukan, nonaktif, atau kata sandi salah.";
            return;
        }

        Session sess = Sessions.getCurrent();
        sess.setAttribute("userNip", user.getNip());
        sess.setAttribute("userName", user.getFullName());
        sess.setAttribute("userRole", user.getRole());
        sess.setAttribute("userUnit", user.getUnit());

        Executions.sendRedirect("/main.zul");
    }

    public String getPasswordInputType() {
        return showPassword ? "text" : "password";
    }

    public boolean isShowPassword() { return showPassword; }
    public void setShowPassword(boolean showPassword) { this.showPassword = showPassword; }

    public String getUsername() { return username; }
    public void setUsername(String username) { this.username = username; }

    public String getPassword() { return password; }
    public void setPassword(String password) { this.password = password; }

    public String getErrorMessage() { return errorMessage; }
    public void setErrorMessage(String errorMessage) { this.errorMessage = errorMessage; }

    public boolean isHasError() { return hasError; }
    public void setHasError(boolean hasError) { this.hasError = hasError; }
}
