
 want to expand my knowledge of FPGAs and my understanding of neural networks by 
training a simple character-recognizing neural network (a single-layer perceptron) and running it 
on the iceBlinkPico FPGA.  I will demonstrate its ability to recognize 8x8 hand-drawn numerals 
by displaying a hand-drawn numeral, followed by the model’s guess, on the ws2812b LED 
matrix we used for Miniproject 3.  I will train the network using the sklearn library in Python, and 
use sklearn’s native 8x8 4-bit greyscale hand-drawn character dataset.  The network will be 
structured with only one layer of weights, with 64 inputs and 10 outputs.  This simple design 
should be able to be trained to achieve an accuracy of around 95%, based on tests I have run 
(using 8-bit weights).  Once I have trained the weights on my computer, I will save them as a 
memory file and bring them into the System Verilog codebase, along with a set of demo 
images.  The weights will be about 640 bytes, the biases will be about 10 bytes, and the test 
images will be about 640 bytes for 20 images.  I will also write out 8x8 glyphs for digits 0-9 to 
display to show the model’s prediction, which will be around 80 bytes.  This all adds to around 
1.4 kb, which fits well within the ~15 kb of block ram on the iceBlinkPico.  This simplifies the 
code. 
  The inference algorithm is, in this case, very simple, and we can run it one weight at a 
time to simplify the code.  It is roughly: 
  For digits 0 through 9 
    For every pixel 
multiply the pixel value to its corresponding weight (digit, pixel)  
and add it to a running total 
Compare the total for each digit, and return the digit with the highest total as the 
model’s guess 
 
This can be implemented on the FPGA simply by doing one step after another, or if I have time 
I can try to optimize it and parallelize it more. 
  To display the results of the inference, I will have the program cycle through the test 
images at the press of the button. It will show a test image with one press, then its guess with a 
second press, then continue on to the next test image with a third press. 
  I think that what I outlined is achievable, but if I have time or if this seems too simple, 
there are several improvements I can make.  I can test the efficacy of giving the weights more 
or less bits, work on optimizing the inference to take fewer clock cycles, or even try to have the 
FPGA communicate with a computer over serial and load in an image drawn by a user. 


Project Description


    In this project, I expanded my knowledge of FPGAs and my understanding of machine learning by training a simple character-recognizing neural network, and developing logic to run it on an FPGA. I trained the single-layer perceptron network on my computer, using Sci-Kit Learn's native 8x8 4-bit greyscale hand-drawn character dataset.  Then I exported the weights and biases into memory files that could be placed on the FPGA, and wrote inference logic that can process an inputted 8x8 image and predict the digit in under 0.2 ms (UPDATE).  I then connected the FPGA to my computer via a Serial-to-UART adapter, implemented a UART reciever on the FPGA, and fed the FPGA images live from a simple drawing app on the computer.  The FPGA displayed its predictions through an 8x8 LED matrix, the control of which was implemented in an earlier class project.  
    
    Explain machine learning concept and process
    The core machine learning concept behind this project is the Machine Learning

    Explain iteration of model types

    I started develpment process for this project by experimenting to find the simplest combination of model architecture and weight sizes that would achieve a high accuracy when trained on the dataset.  I used Sci-Kit Learn in Python to run training, and tested models with hidden layers

    Explain the data processing system ---preprocessing human-made digits

    Explain inference logic


    Explain inference implemntation on FPGA


    Explain testing via test images and button toggle (keep this as an option in the code)

    Show the test image demo with video


    Explain UART implmentation 

    Explain computer-side drawing application made in python (high level)

    Quantify results---show human-drawn digits and the predictions, and show it in video in real time

    

    


    

