// Register every Stimulus controller here (esbuild bundles this file; there
// is no import map, so new controllers must be added by hand).

import { application } from "./application"

import ColorPickerController from "./color_picker_controller"
application.register("color-picker", ColorPickerController)

import ClipboardController from "./clipboard_controller"
application.register("clipboard", ClipboardController)

import MenuController from "./menu_controller"
application.register("menu", MenuController)

import ToastController from "./toast_controller"
application.register("toast", ToastController)

import PhotoUploadController from "./photo_upload_controller"
application.register("photo-upload", PhotoUploadController)

import PasskeyLoginController from "./passkey_login_controller"
application.register("passkey-login", PasskeyLoginController)

import PasskeyRegisterController from "./passkey_register_controller"
application.register("passkey-register", PasskeyRegisterController)

import PasskeySignupController from "./passkey_signup_controller"
application.register("passkey-signup", PasskeySignupController)

import TabBarController from "./tab_bar_controller"
application.register("tab-bar", TabBarController)

import SortableController from "./sortable_controller"
application.register("sortable", SortableController)

import SnowController from "./snow_controller"
application.register("snow", SnowController)
