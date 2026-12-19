"""
The window shows the two steps that turn a drawing into the model's input

  - Auto-fit: stretch the drawing to full height and center it,
     like the digits in the training data.
  - Shrink to 8x8: count the drawn pixels in each 4x4 block (0-16, clipped to 15).

While drawing, the 8x8 image is sent to the FPGA over the CP2102 adapter:
the byte 0xFF, and then the 64 pixel values, row by row.
"""

import matplotlib.pyplot as plt
import numpy as np
import serial
from matplotlib.widgets import Button

CANVAS_SIZE = 32          # the drawing is 32x32, like the dataset
BLOCK_SIZE = 4            # 32 / 4 = 8, so the model input is 8x8
BRUSH_RADIUS = 2.5        # in canvas pixels

BAUD_RATE = 115200
MARKER = 0xFF             
PORT = "/dev/cu.usbserial-0001"   # adapter specific, test


# PREPROCESSING

def auto_fit(canvas):
    """Stretch the drawing to the full height (same scale sideways) and center it."""
    rows, columns = np.nonzero(canvas)
    if len(rows) == 0:
        return canvas

    # Cut out the part that has drawing in it
    cropped = canvas[rows.min():rows.max() + 1, columns.min():columns.max() + 1]
    height, width = cropped.shape

    # Scale it so the height becomes CANVAS_SIZE, keeping its shape
    new_width = round(width * CANVAS_SIZE / height)
    new_width = max(1, min(new_width, CANVAS_SIZE))
    row_picks = np.arange(CANVAS_SIZE) * height // CANVAS_SIZE
    column_picks = np.arange(new_width) * width // new_width
    resized = cropped[row_picks][:, column_picks]

    # Put it in the middle of an empty canvas
    fitted = np.zeros_like(canvas)
    left = (CANVAS_SIZE - new_width) // 2
    fitted[:, left:left + new_width] = resized
    return fitted


def shrink_to_8x8(canvas):
    """Count the drawn pixels in each 4x4 block, clipped to 15 so it fits in 4 bits."""
    blocks_per_side = CANVAS_SIZE // BLOCK_SIZE
    small = np.zeros((blocks_per_side, blocks_per_side), dtype=int)
    for row in range(blocks_per_side):
        for column in range(blocks_per_side):
            block = canvas[row * BLOCK_SIZE:(row + 1) * BLOCK_SIZE,
                           column * BLOCK_SIZE:(column + 1) * BLOCK_SIZE]
            small[row, column] = min(block.sum(), 15)
    return small


# SENDING TO THE FPGA

def open_adapter():
    """Open the CP2102's serial port, or return None if it isn't plugged in."""
    try:
        return serial.Serial(PORT, BAUD_RATE)
    except serial.SerialException:
        return None


def send_image(connection, small_image):
    """Send the marker and the 64 pixels, top-left first, row by row."""
    pixels = [int(value) for value in small_image.flatten()]
    connection.write(bytes([MARKER] + pixels))


# WINDOW

canvas = np.zeros((CANVAS_SIZE, CANVAS_SIZE), dtype=int)
connection = open_adapter()
last_point = None         # where the mouse was on the previous move, while drawing

# matplotlib uses "c" as a toolbar shortcut; take it back for Clear
plt.rcParams["keymap.back"] = [key for key in plt.rcParams["keymap.back"] if key != "c"]


# Drawing box on the left; the two steps stacked on the right at half its size
figure = plt.figure(figsize=(9, 8))
layout = figure.add_gridspec(2, 2, width_ratios=[2, 1], top=0.82, bottom=0.12,
                             left=0.04, right=0.96, wspace=0.08, hspace=0.3)

draw_axes = figure.add_subplot(layout[:, 0])     # both rows of the left column
fit_axes = figure.add_subplot(layout[0, 1])
small_axes = figure.add_subplot(layout[1, 1])

draw_axes.set_anchor("E")                        # keep the boxes close together
fit_axes.set_anchor("W")
small_axes.set_anchor("W")

figure.suptitle("FPGA Digit Classifier", fontsize=28, fontweight="bold")

draw_view = draw_axes.imshow(canvas, cmap="gray_r", vmin=0, vmax=1)
fit_view = fit_axes.imshow(canvas, cmap="gray_r", vmin=0, vmax=1)
small_view = small_axes.imshow(np.zeros((8, 8)), cmap="gray_r", vmin=0, vmax=15)

draw_axes.set_title("Draw here")
fit_axes.set_title("1. Auto-fit")
small_axes.set_title("2. Shrink to 8x8\n(sent to FPGA)")

for axes in (draw_axes, fit_axes, small_axes):
    axes.set_xticks([])
    axes.set_yticks([])

if connection is None:
    status = "No adapter found: drawing only, nothing is sent"

else:
    status = f"Sending to {connection.port}"

figure.text(0.5, 0.9, status, ha="center", fontsize=11, color="gray")

clear_button = Button(figure.add_axes([0.33, 0.035, 0.14, 0.05]), "Clear (c)")


def refresh():
    # redraw the three views and send the 8x8 image to the FPGA
    fitted = auto_fit(canvas)
    small = shrink_to_8x8(fitted)

    draw_view.set_data(canvas)
    fit_view.set_data(fitted)
    small_view.set_data(small)
    figure.canvas.draw_idle()


    # One send takes abt 5.6 ms, quicker than mouse events arrive
    if connection is not None:
        send_image(connection, small)


def paint(x, y):
    # a circle around where you clicked
    rows, columns = np.mgrid[0:CANVAS_SIZE, 0:CANVAS_SIZE]
    inside_brush = (columns - x) ** 2 + (rows - y) ** 2 <= BRUSH_RADIUS ** 2
    canvas[inside_brush] = 1


def paint_line(start, end):
    # Paint dots from start to end, so fast mouse moves don't leave gaps.
    distance = max(abs(end[0] - start[0]), abs(end[1] - start[1]))
    steps = int(distance) + 1
    for step in range(steps + 1):
        fraction = step / steps
        x = start[0] + fraction * (end[0] - start[0])
        y = start[1] + fraction * (end[1] - start[1])
        paint(x, y)


def clear():
    canvas[:] = 0
    refresh()


def on_press(event):
    global last_point

    if event.inaxes is draw_axes and event.button == 1:
        last_point = (event.xdata, event.ydata)
        paint(event.xdata, event.ydata)
        refresh()



def on_move(event):
    global last_point

    if last_point is None or event.inaxes is not draw_axes:
        return                    # mouse isn't down, or it's outside the drawing box

    point = (event.xdata, event.ydata)
    paint_line(last_point, point)
    last_point = point
    refresh()


def on_release(event):
    global last_point
    last_point = None             # the stroke is over


def on_key(event):
    if event.key == "c":
        clear()


figure.canvas.mpl_connect("button_press_event", on_press)
figure.canvas.mpl_connect("motion_notify_event", on_move)
figure.canvas.mpl_connect("button_release_event", on_release)
figure.canvas.mpl_connect("key_press_event", on_key)
clear_button.on_clicked(lambda event: clear())

plt.show()
