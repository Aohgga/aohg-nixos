# PAM 模块说明

- `nixos` 下的 PAM 模块来自 nixpkgs，依赖较多，框架内部仍在整理。
- 框架自己的 PAM 和用户会话集成主要在 `system/framework/modules/dinit/user.nix` 与相关服务模块中。
- 修改 PAM 配置时要同时检查 login、greetd、sshd 和 turnstile 的会话栈。
